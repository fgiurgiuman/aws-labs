# prod-vpc (lab3-6-mgmt)
# AWS account: management

Terraform project (AWS `us-east-1`, management account) that attaches the existing `prod-vpc` to the shared transit gateway `lab-tgw-share` and launches two EC2 instances from the launch templates created by `prod-vpc-setup-mgmt`.

## Resources

The network itself (VPC, subnets, route tables, internet gateway, NACLs, EC2 security groups, launch templates, SSM role) is created by `prod-vpc-setup-mgmt` (HCP Terraform workspace `prod-vpc-setup-mgmt`). **Apply that project first**; this project only looks those resources up and adds to them.

Created by this project:

| Resource | Name | Details |
|---|---|---|
| TGW VPC attachment | `prod-vpc-lab-tgw-share-attachment` | App subnets only |
| Route | in `prod-app-rt` | `172.16.16.128/26` to the shared transit gateway |
| SG rules | in `prod-app-ec2-sg` | ICMP echo request in / echo reply out, TCP 8080 in and out with `172.16.16.128/26` |
| SG rules | in `prod-app-ec2-sg` | TCP 8080 in and out with `172.16.20.128/26` (data use1a) |
| SG rules | in `prod-data-ec2-sg` | TCP 8080 in and out with `172.16.20.0/26` (app use1a) |
| NACL rules 300 (in/out), 320 (out) | in `prod-app-nacl` | TCP 8080 with `172.16.16.128/26`; outbound ephemeral TCP 1024-65535 to it |
| NACL rules 310 (in/out), 330 (out) | in `prod-app-nacl` | TCP 8080 with `172.16.20.128/26`; outbound ephemeral TCP 1024-65535 to it |
| NACL rules 300 (in/out) | in `prod-data-nacl` | TCP 8080 with `172.16.20.0/26` |
| EC2 instance | `prod-data-ec2-use1-az1` | Launch template `prod-data-ec2-use1-az1-lt`, version `$Latest` |
| EC2 instance | `prod-app-ec2-use1-az1` | Launch template `prod-app-ec2-use1-az1-lt`, version `$Latest` (v2: no public IPv4) |

Looked up, not managed (created by `prod-vpc-setup-mgmt`): VPC `prod-vpc` and subnets `prod-app-subnet-use1a` / `prod-app-subnet-use1b` (by `Name` tag), route table `prod-app-rt` (by `Name` tag), security groups `prod-app-ec2-sg` and `prod-data-ec2-sg` (by group name), network ACLs `prod-app-nacl` and `prod-data-nacl` (by `Name` tag), and the launch templates (by name). The data subnets are intentionally not attached.

## Files

- `main.tf`: Terraform, HCP Terraform backend and provider configuration. The provider refuses any account other than `var.AWS_ACCOUNT_ID_MGMT`.
- `variables.tf`: `region`, `AWS_ACCOUNT_ID_MGMT`, `vpc_name`, `attachment_subnet_names`, `ram_share_name`, `peer_lab_private_subnet_cidr`, `app_subnet_use1a_cidr`, `data_subnet_use1a_cidr`.
- `tgw.tf`: VPC/subnet lookups, RAM lookup of the shared TGW, the attachment, and the route in `prod-app-rt`.
- `nacl.tf`: TCP 8080 and outbound ephemeral rules added to the existing network ACLs.
- `sg.tf`: ICMP and TCP 8080 rules added to the existing app and data security groups.
- `ec2.tf`: the two EC2 instances and the launch template lookups.
- `outputs.tf`: attachment ID and EC2 instance IDs.

## Account ID

`AWS_ACCOUNT_ID_MGMT` has no default. It comes from the environment variable `TF_VAR_AWS_ACCOUNT_ID_MGMT` in the HCP Terraform variable set `ACCOUNT_ID_MGMT`, which must be attached to workspace `lab3-6-mgmt`.

## Usage

Requires Terraform >= 1.3 and AWS credentials for the target account (for example `aws login` or `aws configure sso`).

```bash
terraform init
terraform fmt -recursive
terraform validate
terraform plan
```

Apply only after reviewing the plan.

## Transit gateway attachment

`lab-tgw-share` is owned by another account and shared via AWS RAM. Owner tags are not visible here, so the TGW ID is derived from the resource share: `data.aws_ram_resource_share` (`resource_owner = "OTHER-ACCOUNTS"`, name from `var.ram_share_name`, default `lab-tgw-share`) returns the TGW ARN, and the `tgw-...` ID is taken from it. The share must contain exactly one transit gateway. The VPC is attached through the two app subnets. The attachment may stay `pendingAcceptance` until the TGW owner accepts it (unless auto-accept is enabled).

## EC2 instances

Each instance is built from an existing launch template (looked up by name). Both instances use version `$Latest`; the version is set per instance in `local.ec2_launch_templates`. The subnet comes from the template's network interface; `subnet_id` must not be set on the instance, because AWS rejects it together with template network interfaces. With `$Latest`, a new template version changes the instance on the next plan.

## Notes

- NACL rule numbers 100-130 belong to `prod-vpc-setup-mgmt`, which also reserves 200+ on `prod-app-nacl` for `ssm-vpce-with-ngw-mgmt`. The rules here use 300-330 (data NACL: 300); check that project does not use the same numbers. Egress and ingress numbers are separate namespaces.
- The app NACL has no outbound ephemeral rule in `prod-vpc-setup-mgmt`, so this project adds it for the peer and data CIDRs. The data NACL already allows ephemeral TCP in from anywhere and out to the VPC CIDR.
- Launch template `prod-app-ec2-use1-az1-lt` v1 (default) has a public IPv4; v2 does not. `$Latest` selects v2.
