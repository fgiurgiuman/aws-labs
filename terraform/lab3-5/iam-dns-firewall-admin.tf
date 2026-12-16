variable "AWS_ACCOUNT_ID" {
  description = "Lab AWS account ID. Set by TF_VAR_AWS_ACCOUNT_ID from the HCP Terraform variable set ACCOUNT_ID"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.AWS_ACCOUNT_ID))
    error_message = "AWS_ACCOUNT_ID must be a 12-digit AWS account ID."
  }
}

variable "DNS_ADMIN_SSO_SESSION" {
  description = "SSO session allowed to assume the DNS Firewall admin role, as <permission-set role name>/<SSO user name>. Set by TF_VAR_DNS_ADMIN_SSO_SESSION in HCP Terraform"
  type        = string

  validation {
    condition     = can(regex("^AWSReservedSSO_[^/]+/[^/]+$", var.DNS_ADMIN_SSO_SESSION))
    error_message = "DNS_ADMIN_SSO_SESSION must look like AWSReservedSSO_<set>_<suffix>/<user>."
  }
}

data "aws_caller_identity" "current" {}

data "aws_region" "current" {}

locals {
  resolver_arn_prefix = "arn:aws:route53resolver:${data.aws_region.current.region}:${data.aws_caller_identity.current.account_id}"
}

# Administers DNS Firewall rule groups and rules, but cannot detach the firewall from a VPC.
data "aws_iam_policy_document" "dns_firewall_admin" {
  statement {
    sid = "RuleGroupsAndRules"
    actions = [
      "route53resolver:CreateFirewallRuleGroup",
      "route53resolver:DeleteFirewallRuleGroup",
      "route53resolver:GetFirewallRuleGroup",
      "route53resolver:CreateFirewallRule",
      "route53resolver:UpdateFirewallRule",
      "route53resolver:DeleteFirewallRule",
      "route53resolver:ListFirewallRules",
      "route53resolver:ListTagsForResource",
      "route53resolver:TagResource",
      "route53resolver:UntagResource",
    ]
    resources = ["${local.resolver_arn_prefix}:firewall-rule-group/*"]
  }

  # Creating or updating a rule also needs the domain list the rule points to (read-only otherwise).
  statement {
    sid = "DomainListsUsedByRules"
    actions = [
      "route53resolver:CreateFirewallRule",
      "route53resolver:UpdateFirewallRule",
      "route53resolver:GetFirewallDomainList",
      "route53resolver:ListFirewallDomains",
    ]
    resources = ["${local.resolver_arn_prefix}:firewall-domain-list/*"]
  }

  statement {
    sid = "ReadOnlyListing"
    actions = [
      "route53resolver:ListFirewallRuleGroups",
      "route53resolver:ListFirewallDomainLists",
      "route53resolver:ListFirewallRuleGroupAssociations",
    ]
    resources = ["*"]
  }

  statement {
    sid       = "ReadAssociations"
    actions   = ["route53resolver:GetFirewallRuleGroupAssociation"]
    resources = ["${local.resolver_arn_prefix}:firewall-rule-group-association/*"]
  }

  # Keeps the firewall attached to the VPC even if another policy is later added to the role.
  statement {
    sid    = "DenyDisablingTheFirewallForTheVpc"
    effect = "Deny"
    actions = [
      "route53resolver:DisassociateFirewallRuleGroup",
      "route53resolver:UpdateFirewallRuleGroupAssociation",
      "route53resolver:AssociateFirewallRuleGroup",
      "route53resolver:UpdateFirewallConfig",
    ]
    resources = ["*"]
  }
}

resource "aws_iam_policy" "dns_firewall_admin" {
  name        = "lab-dns-firewall-admin"
  description = "Administer DNS Firewall rule groups and rules; cannot detach the firewall from a VPC"
  policy      = data.aws_iam_policy_document.dns_firewall_admin.json
}

data "aws_iam_policy_document" "dns_firewall_admin_trust" {
  statement {
    actions = ["sts:AssumeRole"]

    # Only this IAM Identity Center (SSO) session: permission-set role AWSReservedSSO_Admin_..., session name = SSO user name.
    principals {
      type        = "AWS"
      identifiers = ["arn:aws:sts::${var.AWS_ACCOUNT_ID}:assumed-role/${var.DNS_ADMIN_SSO_SESSION}"]
    }
  }
}

resource "aws_iam_role" "dns_firewall_admin" {
  name               = "lab-dns-firewall-admin-role"
  description        = "Assumable only by one IAM Identity Center session; administers DNS Firewall rule groups and rules"
  assume_role_policy = data.aws_iam_policy_document.dns_firewall_admin_trust.json
}

resource "aws_iam_role_policy_attachment" "dns_firewall_admin" {
  role       = aws_iam_role.dns_firewall_admin.name
  policy_arn = aws_iam_policy.dns_firewall_admin.arn
}
