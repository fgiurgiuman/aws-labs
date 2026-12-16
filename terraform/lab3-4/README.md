# lab3-4 (Infrastructure Security)

Terraform configuration for AWS (`us-east-1`), run in HCP Terraform (organization `TheLinuX`, workspace `labs`).

## What it does

- **Private EC2 instance**, created from the launch template `lt-0b6766dbcf12bb477` (version `$Latest`). The subnet and security groups come from the template. Tag changes are ignored (`ignore_changes`).
- **Firewall networking:** subnet `lab-nfw-subnet-use1a` (`172.16.17.0/26`, `us-east-1a`), route table `lab-nfw-rt` (only the automatic local route) and NACL `lab-nfw-nacl` (allows all IPv4 traffic).
- **NAT gateway** `lab-nat-gw` with EIP `lab-nat-eip`, in the existing public subnet `lab-public-subnet-use1a`.
- **AWS Network Firewall (classic)** `lab-nfw-classic`, in `lab-vpc`:
  - delete protection and subnet change protection disabled;
  - policy `lab-nfw-classic-policy-<suffix>`: stateless default `aws:drop`, stateful `STRICT_ORDER` with `aws:drop_established` and `aws:alert_established`;
  - `lab-nfw-stateless-rg-<suffix>`: forwards to the stateful engine only ICMP to/from `8.8.8.8` and TCP 443 (request and response);
  - `lab-nfw-stateful-rg-<suffix>`: allows TLS (by SNI) to `aws.amazon.com`, `docs.aws.amazon.com`, `cdn.amazonlinux.com` and `*.s3.dl.amazonaws.com` (Amazon Linux 2023 repositories), plus ICMP to `8.8.8.8`;
  - `ALERT` logging to `lab/nfw/alerts` and `FLOW` logging to `lab/nfw/flows` (CloudWatch, 3-day retention), both created by Terraform.
- **Routes through the firewall:**
  - `lab-private-rt`: `0.0.0.0/0` to the firewall endpoint;
  - `lab-nfw-rt`: `0.0.0.0/0` to the NAT gateway;
  - `lab-public-rt`: `172.16.16.128/26` to the firewall endpoint (return route).

Traffic flow:

```
private instance → lab-private-rt → firewall endpoint → lab-nfw-rt → NAT gateway → lab-public-rt → internet
return: internet → NAT gateway → lab-public-rt (172.16.16.128/26) → firewall endpoint → private subnet
```

## Files

- `main.tf` — `terraform` block (HCP backend, providers), AWS provider, `vpc_id` variable.
- `private-ec2.tf` — the EC2 instance and outputs.
- `networking.tf` — VPC (looked up by name), firewall subnet, route table and NACL, log groups.
- `nat-gw.tf` — NAT gateway, EIP and the `lab-nfw-rt` route to the NAT.
- `net-firewall.tf` — rule groups, policy, firewall, logging and routes to the endpoint.

## Requirements

- Terraform `>= 1.7`, AWS provider `~> 6.0`, `random` provider `~> 3.0`.
- AWS credentials (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`) set as environment variables in the HCP workspace.
- Existing resources in the account, looked up by name (`Name` tag): `lab-vpc`, `lab-public-subnet-use1a`, `lab-private-rt`, `lab-public-rt`.

## Usage

```bash
terraform init
terraform plan
terraform apply
```

Outputs: `instance_id`, `private_ip`.

## Caveats

- **Suffixed names:** the rule groups and the policy have a random suffix (`random_id`) so that `create_before_destroy` can create the new resource before deleting the old one. The suffix changes only when `rule_order` or the capacity changes, and the resources are then recreated.
- **New traffic:** the policy denies everything by default. Any new destination must be allowed in both rule groups (stateless `forward_to_sfe` and stateful `pass`).
- **Next-gen:** the next-gen rule group and policy are created manually, because the AWS provider does not support them.
- **Transparent filtering** cannot be set from Terraform.
- **Deep threat inspection** does not apply to custom rule groups.
- Looked-up names must be unique within the VPC.
