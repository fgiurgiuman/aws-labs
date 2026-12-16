# Allow-list model: the ALLOW rules (lowest priority numbers) are evaluated first and the
# catch-all deny_all rule (highest number) blocks every other query.
resource "aws_route53_resolver_firewall_rule_group" "blocked" {
  name = "labs-domains-blocked-rg"
}

# The apex domain is not matched by the wildcard, so both entries are required.
resource "aws_route53_resolver_firewall_domain_list" "allowed_laitek" {
  name    = "lab-dns-domains-laitek"
  domains = ["laitek.com", "*.laitek.com"]

  # A new list is created and the rule repointed before the old one is deleted (a list in use cannot be deleted).
  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_resolver_firewall_rule" "allow_laitek" {
  name                    = "allow-laitek-com"
  firewall_rule_group_id  = aws_route53_resolver_firewall_rule_group.blocked.id
  firewall_domain_list_id = aws_route53_resolver_firewall_domain_list.allowed_laitek.id
  priority                = 100
  action                  = "ALLOW"
}

resource "aws_route53_resolver_firewall_domain_list" "allowed_enlitic" {
  name    = "lab-dns-domains-enlitic"
  domains = ["enlitic.com", "*.enlitic.com"]

  lifecycle {
    create_before_destroy = true
  }
}

# Rules in one rule group are created sequentially to avoid concurrent-modification errors.
resource "aws_route53_resolver_firewall_rule" "allow_enlitic" {
  name                    = "allow-enlitic-com"
  firewall_rule_group_id  = aws_route53_resolver_firewall_rule_group.blocked.id
  firewall_domain_list_id = aws_route53_resolver_firewall_domain_list.allowed_enlitic.id
  priority                = 110
  action                  = "ALLOW"

  depends_on = [aws_route53_resolver_firewall_rule.allow_laitek]
}

resource "aws_route53_resolver_firewall_domain_list" "allowed_google" {
  name    = "lab-dns-domains-google"
  domains = ["google.com", "*.google.com"]

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_resolver_firewall_rule" "allow_google" {
  name                    = "allow-google-com"
  firewall_rule_group_id  = aws_route53_resolver_firewall_rule_group.blocked.id
  firewall_domain_list_id = aws_route53_resolver_firewall_domain_list.allowed_google.id
  priority                = 120
  action                  = "ALLOW"

  depends_on = [aws_route53_resolver_firewall_rule.allow_enlitic]
}

resource "aws_route53_resolver_firewall_domain_list" "allowed_giurgiuman" {
  name    = "lab-dns-domains-giurgiuman"
  domains = ["giurgiuman.ro", "*.giurgiuman.ro"]

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_resolver_firewall_rule" "allow_giurgiuman" {
  name                    = "allow-giurgiuman-ro"
  firewall_rule_group_id  = aws_route53_resolver_firewall_rule_group.blocked.id
  firewall_domain_list_id = aws_route53_resolver_firewall_domain_list.allowed_giurgiuman.id
  priority                = 130
  action                  = "ALLOW"

  depends_on = [aws_route53_resolver_firewall_rule.allow_google]
}

# AWS names the instance needs (service endpoints, Amazon Linux repositories, EC2 internal hostnames).
# This list is a best guess: check the query logs for blocked names after the first apply.
resource "aws_route53_resolver_firewall_domain_list" "allowed_aws" {
  name = "lab-dns-domains-aws"
  domains = [
    "amazonaws.com",
    "*.amazonaws.com",
    "amazonlinux.com",
    "*.amazonlinux.com",
    "ec2.internal",
    "*.ec2.internal",
  ]

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_resolver_firewall_rule" "allow_aws" {
  name                    = "allow-aws"
  firewall_rule_group_id  = aws_route53_resolver_firewall_rule_group.blocked.id
  firewall_domain_list_id = aws_route53_resolver_firewall_domain_list.allowed_aws.id
  priority                = 140
  action                  = "ALLOW"

  depends_on = [aws_route53_resolver_firewall_rule.allow_giurgiuman]
}

resource "aws_route53_resolver_firewall_domain_list" "all" {
  name    = "lab-dns-domains-all"
  domains = ["*"]

  lifecycle {
    create_before_destroy = true
  }
}

# Created last, so the deny never exists before the allow rules.
resource "aws_route53_resolver_firewall_rule" "deny_all" {
  name                    = "deny-all"
  firewall_rule_group_id  = aws_route53_resolver_firewall_rule_group.blocked.id
  firewall_domain_list_id = aws_route53_resolver_firewall_domain_list.all.id
  priority                = 1000
  action                  = "BLOCK"
  block_response          = "NXDOMAIN"

  depends_on = [aws_route53_resolver_firewall_rule.allow_aws]
}

data "aws_vpc" "lab" {
  filter {
    name   = "tag:Name"
    values = ["lab-vpc"]
  }
}

resource "aws_route53_resolver_firewall_rule_group_association" "blocked" {
  name                   = "labs-domains-blocked-rg-assoc"
  firewall_rule_group_id = aws_route53_resolver_firewall_rule_group.blocked.id
  vpc_id                 = data.aws_vpc.lab.id
  priority               = 101
  mutation_protection    = "DISABLED"
}
