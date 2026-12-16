# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

`lab3-5` is a directory in a multi-lab repo of Terraform labs for the AWS Certified Security - Specialty (SCS-C03) exam. The `lab3-X` labs cover the Infrastructure Security domain (the root `README.md` lists the domains).

Single Terraform root module (`us-east-1`) that configures Route 53 Resolver DNS Firewall for the existing `lab-vpc`:

- `main.tf` - `terraform` block (HCP `cloud` backend, `aws` provider `~> 6.0`) and AWS provider.
- `dns-firewall.tf` - one rule group (`labs-domains-blocked-rg`, the name is historical) set up as an allow list with default deny: six rules, each with its own domain list (apex plus `*.` wildcard, both needed). ALLOW rules: `laitek.com` (priority 100), `enlitic.com` (110, also covers `mail.enlitic.com`), `google.com` (120), `giurgiuman.ro` (130), AWS names (140, best-guess list: `amazonaws.com`, `amazonlinux.com`, `ec2.internal` and their subdomains). Last, `deny-all` (1000): list `*`, `BLOCK`/`NXDOMAIN`. Also the `lab-vpc` lookup (by `tag:Name`) and the rule group association (priority 101, because AWS rejected 100 as reserved).
- `moved.tf` - `moved` blocks for the renamed lists and rules. Keep it committed with `dns-firewall.tf`.
- `route53-resolver.tf` - CloudWatch log group `/route53resolver/lab-dns-firewall` (3-day retention), Resolver query logging configuration and its association with `lab-vpc` (reuses `data.aws_vpc.lab` from `dns-firewall.tf`).
- `public-ec2.tf` - `aws_instance.public` from the launch template `lab-public-ec2-use1-az1-lt` (looked up by name, version `$Latest`; subnet, security groups and AMI come from the template), tagged `Name = public-ec2-<2 hex chars>` from `random_id.public_ec2`. The `random` provider (`~> 3.0`) is declared in `main.tf`.
- `iam-dns-firewall-admin.tf` - IAM policy `lab-dns-firewall-admin` (admin on DNS Firewall rule groups and rules, read-only on domain lists, explicit deny on disassociating the rule group, updating the association and `UpdateFirewallConfig`) and role `lab-dns-firewall-admin-role`, assumable only by the SSO session in `var.DNS_ADMIN_SSO_SESSION` (role-session principal in account `var.AWS_ACCOUNT_ID`, assumed to be the account of the SSO role). ARNs are built from `data.aws_caller_identity` and `data.aws_region`. A rule admin can still weaken filtering by deleting rules or setting `ALLOW`; the policy does not prevent that.
- `outputs.tf` - rule group ID and ARN, instance ID and public IP, admin role ARN.

## Commands

```bash
terraform init -backend=false   # local validate without credentials
terraform fmt -check
terraform validate
terraform plan                  # needs `terraform login`; runs in HCP
```

There are no tests. Verification is `dig` from an instance in the VPC (see `README.md`).

## Architecture notes

- The six rules write to the same rule group, so they are chained with `depends_on` (`allow_laitek` -> `allow_enlitic` -> `allow_google` -> `allow_giurgiuman` -> `allow_aws` -> `deny_all`) to avoid concurrent-edit conflicts. `deny_all` stays last, so the deny never exists before the allows. Keep the chain when adding rules, and pick unused priorities: new ALLOW rules need a priority below 1000, or they never match.
- Terraform addresses follow `allowed_<name>` (domain list) and `allow_<name>` (rule); the catch-all is `all` (list) and `deny_all` (rule). The rule group and the association are both named `blocked`. The AWS names of the domain lists are `lab-dns-domains-<name>`, and the lists use `create_before_destroy` because a list still referenced by a rule cannot be deleted.
- The rule group is associated with the live VPC, so rule changes take effect immediately and `deny_all` blocks everything not allowed. Before changing rules or lists, read the plan for replacements (the `moved` blocks only carry state across renames) and check the query logs for names the allow lists miss (`api.aws`, `in-addr.arpa`, private zones and other regions' `compute.internal` are not listed).
- A new domain needs its own ALLOW list and rule, otherwise `deny_all` blocks it. An allowed domain whose CNAME target is outside the lists is blocked too (DNS Firewall checks redirection chains by default).

## Conventions carried over from the sibling lab (`../lab3-4`)

`../lab3-4` is the only existing reference. It is a single root module in `us-east-1` with the `terraform` block in `main.tf` and the resources split into `networking.tf`, `nat-gw.tf`, `net-firewall.tf` and `private-ec2.tf`. See its `CLAUDE.md` for details. Patterns worth following unless the user says otherwise:

- State and runs go through HCP Terraform (`cloud` block, org `TheLinuX`, workspace `labs`). AWS credentials are env vars in the HCP workspace, not local. `terraform init -backend=false` allows a local `validate` without credentials.
- The existing lab VPC (`lab-vpc`) and its subnets and route tables are looked up with data sources by `tag:Name`, not created.
- Everything in the repo (code, comments, README) is in English.

## Guardrails

- `.claude/hookify.block-tf-apply-destroy.local.md` blocks `terraform apply` and `terraform destroy` in Bash. Run `terraform plan` and show the result instead, and wait for explicit confirmation before any apply.
- `*.tfvars`, `*.tfstate*`, `.terraform/` and `CLAUDE.local.md` are gitignored (repo root `.gitignore`).
