# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Overview

Single Terraform root module for an AWS lab (`us-east-1`): a private EC2 instance from an existing launch template, plus an AWS Network Firewall (classic) with its own subnet, NACL, NAT gateway and routes, inserted between the private subnet and the internet. Everything in the repo is in English: code, comments, README.md and this file. Only the conversation with the user is in Romanian.

- `main.tf` — `terraform` block (HCP `cloud` backend, `aws` and `random` providers), AWS provider, `vpc_id` variable.
- `private-ec2.tf` — `aws_instance.from_lt` (subnet and security groups come from the launch template, version `$Latest`, `ignore_changes = [tags, tags_all]`), outputs `instance_id`/`private_ip`.
- `networking.tf` — VPC lookup (`data.aws_vpc.lab`, by `vpc_name`), public subnet lookup, firewall subnet/route table (`lab-nfw-rt`)/NACL, CloudWatch log groups `lab/nfw/alerts` and `lab/nfw/flows`.
- `nat-gw.tf` — NAT gateway `lab-nat-gw` (EIP `lab-nat-eip`) and the `lab-nfw-rt` default route to it.
- `net-firewall.tf` — rule groups, firewall policy, firewall, logging configuration, routes to the firewall endpoint.

## Commands

```bash
terraform init
terraform validate
terraform fmt
terraform plan
terraform apply
```

State and runs are remote: the `cloud` block targets HCP Terraform (org `TheLinuX`, workspace `labs`). `terraform login` is needed locally, and AWS credentials live as env vars in the HCP workspace, not locally. There are no tests. For a local `validate`, `terraform init -backend=false` works without credentials.

## Architecture notes

- Looked up with data sources by `tag:Name` (must be unique within the VPC): VPC `lab-vpc`, subnet `lab-public-subnet-use1a`, route tables `lab-private-rt` and `lab-public-rt`. Everything else is created here.
- Traffic path: private instance -> `lab-private-rt` default -> firewall endpoint -> `lab-nfw-rt` default -> NAT gateway -> `lab-public-rt` -> internet. Return path uses `lab-public-rt` `172.16.16.128/26` -> firewall endpoint. The firewall sits before the NAT, so it sees the real source IP.
- The firewall endpoint ID comes from `local.firewall_endpoint_id` (`firewall_status[0].sync_states`, AZ `us-east-1a`). `aws_route.private_default` and `aws_route.public_172_to_firewall` depend on it, so the firewall must exist first.
- Rule groups and the policy are named `lab-nfw-*-<hex>` where the suffix is `random_id.nfw`. `keepers` track `rule_order` and both capacities, the immutable settings. All three resources use `create_before_destroy` so a replacement creates the new policy and moves the firewall to it before the old one is deleted (deleting a policy in use blocks forever). Do not rename them without a suffix, and if you change another immutable field, add it to `keepers`.
- Policy: stateless default `aws:drop`, stateful `STRICT_ORDER` with `aws:drop_established` + `aws:alert_established`. Everything is denied unless allowed in both layers: the stateless rule group forwards (`aws:forward_to_sfe`) only ICMP to/from `8.8.8.8` and TCP 443, and the stateful rule group (Suricata `rules_string`) passes TLS by SNI (`aws.amazon.com`, `docs.aws.amazon.com`, `cdn.amazonlinux.com`, `*.s3.dl.amazonaws.com`) and ICMP to `8.8.8.8`. A new destination needs a rule in each. Rule changes in place do not recreate; `rule_order`/capacity changes do.
- Logging sends ALERT logs to `lab/nfw/alerts` and FLOW logs to `lab/nfw/flows`.
- Provider limits (hashicorp/aws 6.73.0): no next-gen rule groups/policies, no no-source-preservation mode, no "transparent filtering", and `deep_threat_inspection` is rejected on custom rule groups ("rule group must be a managed resource"). The next-gen policy is created by hand, and the data source cannot read it.
