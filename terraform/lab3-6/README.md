# lab3-6 (Infrastructure Security)

Terraform configuration for AWS (`us-east-1`), run in HCP Terraform (organization `TheLinuX`, workspace `lab3-6`).

## What it does

Creates an AWS Transit Gateway, attaches `lab-vpc` to it and shares it, through AWS RAM, with the management account (`var.AWS_ACCOUNT_ID_MGMT`). It also launches two EC2 instances from existing launch templates.

| Resource | Name | Notes |
|---|---|---|
| `aws_ec2_transit_gateway.lab` | `lab-tgw` | Default route table association and propagation enabled, DNS support and VPN ECMP enabled. |
| `aws_ec2_transit_gateway_vpc_attachment.lab` | `lab-vpc-tgw-attachment` | Attaches `lab-vpc` through `lab-private-subnet-use1a` and `lab-public-subnet-use1b` (looked up by `tag:Name`). |
| `aws_route.private_to_prod_app_subnet_peer` | | In the existing `lab-private-rt`: `172.16.20.0/26` (prod-app-subnet-peer) to the transit gateway. |
| `aws_vpc_security_group_ingress_rule.icmp_echo_request`, `aws_vpc_security_group_egress_rule.icmp_echo_reply` | `lab-{public,private}-icmp-echo-request-in`, `...-icmp-echo-reply-out` | ICMP echo request in and echo reply out for `172.16.20.0/26`, on the existing `lab-public-ec2-sg` and `lab-private-ec2-sg` (one rule per group). |
| `aws_vpc_security_group_ingress_rule.app_8080_in`, `aws_vpc_security_group_egress_rule.app_8080_out` | `lab-{public,private}-tcp-8080-in`, `...-out` | TCP 8080 from and to prod-app-subnet-peer on the same two groups. |
| `aws_network_acl_rule.private` | | On the existing `lab-private-nacl`, rules 300-320: TCP 8080 in and out, ICMP echo request in, TCP 1024-65535 out and ICMP echo reply out, all for the peer CIDR. |
| `aws_network_acl_rule.public` | | On the existing `lab-public-nacl`, rules 300-350: TCP 8080, ICMP and ephemeral TCP between the peer and VPC CIDRs, for the transit gateway interface in `lab-public-subnet-use1b`. |
| `aws_ram_resource_share.tgw` | `lab-tgw-share` | Resource share with `allow_external_principals = true`. |
| `aws_ram_resource_association.tgw` | | Adds the TGW to the share. |
| `aws_ram_principal_association.shared_account` | | Shares with `var.AWS_ACCOUNT_ID_MGMT`, set by `TF_VAR_AWS_ACCOUNT_ID_MGMT` in the HCP Terraform variable set `ACCOUNT_ID_MGMT`. |
| `aws_instance.private` | `lab-private-ec2` | Launched from `lab-private-ec2-use1a`, version `$Latest`. |
| `aws_instance.public` | `lab-public-ec2-no-public-ip` | Launched from `lab-public-ec2-use1a`, version `$Latest`. |

## Files

- `main.tf` — `terraform` block (HCP backend, `aws` provider `~> 6.0`) and provider.
- `tgw.tf` — transit gateway, VPC and subnet lookups, VPC attachment, route in `lab-private-rt`.
- `ec2.tf` — launch template lookups and the two EC2 instances (subnet, security groups and AMI come from the templates).
- `sg.tf` — lookup of `lab-public-ec2-sg` and `lab-private-ec2-sg` and the ICMP and TCP 8080 rules.
- `nacl.tf` — lookup of `lab-private-nacl` and `lab-public-nacl` and the rules added to them (numbers from 300).
- `ram.tf` — RAM resource share, TGW association, principal association.
- `variables.tf` — `AWS_ACCOUNT_ID`, `AWS_ACCOUNT_ID_MGMT`, `vpc_name`, `attachment_subnet_names`, `prod_app_subnet_peer_cidr`.
- `outputs.tf` — TGW ID and ARN, attachment ID, resource share ARN.

## Usage

```bash
terraform init -backend=false   # local validate without credentials
terraform fmt -check
terraform validate
terraform plan                  # needs `terraform login`; runs in HCP
```

## Notes

- Depends on the VPC built by `lab-vpc-setup` (`resources/terraform/lab-vpc-setup`): `lab-vpc`, its subnets, `lab-private-rt`, `lab-public-ec2-sg`, `lab-private-ec2-sg`, `lab-private-nacl` and `lab-public-nacl` are looked up by name. The rules here use NACL rule numbers from 300; that project uses 100-130. The launch templates must use those security groups.
- Account guard: the `aws` provider has `allowed_account_ids = [var.AWS_ACCOUNT_ID]` (the lab account). The variable has no default: it comes from `TF_VAR_AWS_ACCOUNT_ID` in the HCP Terraform variable set `ACCOUNT_ID`, which must be attached to workspace `lab3-6`. Terraform stops with an error if the credentials belong to another account. The guard needs credentials, so it is not checked by `terraform validate`.
- If the management account is outside this AWS Organization, it must accept the invitation (`aws ram get-resource-share-invitations`, then `aws ram accept-resource-share-invitation --resource-share-invitation-arn <arn>`). Inside the Organization with RAM sharing enabled, the share is active without an invitation. The other account then creates its own VPC attachment to the TGW; this account must accept it unless `auto_accept_shared_attachments` is enabled (it is not).

- Only `lab-private-rt` has a route toward the TGW (`172.16.20.0/26`). Traffic also needs a TGW route to that CIDR (for example propagated from the prod-app-subnet-peer attachment) and a return route on the prod-app-subnet-peer side. The attachment uses the TGW default route table.
- `$Latest` is resolved at plan time, so a new template version shows up as a change on the instances. The launch templates are looked up, not managed here.
- The instances are billed per hour while running. Attachments are billed per hour plus per GB processed; the TGW itself has no hourly charge. Destroy it when finished.
