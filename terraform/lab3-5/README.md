# lab3-5 (Infrastructure Security)

Terraform configuration for AWS (`us-east-1`), run in HCP Terraform (organization `TheLinuX`, workspace `labs`).

## What it does

Route 53 Resolver DNS Firewall for the lab VPC, set up as an allow list: only the domains below (and the AWS names the instance needs) resolve, every other query is denied. Rules are evaluated from the lowest priority number up and the first match wins, so the ALLOW rules come first and the catch-all deny comes last:

| Domain list | Domains | Rule (priority) | Action |
|---|---|---|---|
| `lab-dns-domains-laitek` | `laitek.com`, `*.laitek.com` | `allow-laitek-com` (100) | `ALLOW` |
| `lab-dns-domains-enlitic` | `enlitic.com`, `*.enlitic.com` | `allow-enlitic-com` (110) | `ALLOW` |
| `lab-dns-domains-google` | `google.com`, `*.google.com` | `allow-google-com` (120) | `ALLOW` |
| `lab-dns-domains-giurgiuman` | `giurgiuman.ro`, `*.giurgiuman.ro` | `allow-giurgiuman-ro` (130) | `ALLOW` |
| `lab-dns-domains-aws` | `amazonaws.com`, `amazonlinux.com`, `ec2.internal` and their subdomains | `allow-aws` (140) | `ALLOW` |
| `lab-dns-domains-all` | `*` | `deny-all` (1000) | `BLOCK` with `NXDOMAIN` |

- Both the apex and the wildcard entry are needed in each list, because the wildcard does not match the apex domain.
- All rules live in the rule group `labs-domains-blocked-rg` (the name is historical), associated with `lab-vpc` by `labs-domains-blocked-rg-assoc` (priority 101, mutation protection disabled).
- Query logging: the CloudWatch log group `/route53resolver/lab-dns-firewall` (3-day retention) receives the logs of the Resolver query logging configuration `lab-route53resolver-query-logs`, which is associated with `lab-vpc`. It logs every query from the VPC, not only the blocked ones.

```
instance in lab-vpc → Route 53 Resolver → DNS Firewall (labs-domains-blocked-rg)
  laitek.com, enlitic.com, google.com, giurgiuman.ro (and subdomains)  → resolved normally
  amazonaws.com, amazonlinux.com, ec2.internal (and subdomains)        → resolved normally
  anything else                                                         → NXDOMAIN
```

## Files

- `main.tf` — `terraform` block (HCP backend, `aws` provider) and AWS provider.
- `dns-firewall.tf` — six domain lists, the rule group, six rules (chained with `depends_on`, so they are created one at a time and the deny rule last), the VPC lookup and the association.
- `moved.tf` — `moved` blocks for the resources renamed when the rule group became an allow list. Keep it committed with `dns-firewall.tf`, otherwise the plan destroys and recreates those resources. The `moved` blocks only carry state across the Terraform renames: the plan can still replace lists or rules (renamed lists, changed domain list or action), so read the plan for replacements before applying.
- `route53-resolver.tf` — CloudWatch log group, Resolver query logging configuration and its association with the VPC.
- `public-ec2.tf` — EC2 instance created from the launch template `lab-public-ec2-use1-az1-lt` (version `$Latest`; subnet, security groups and AMI come from the template). It is tagged `Name = public-ec2-XX`, where `XX` is two hex characters from a `random_id`, generated once and kept in state.
- `iam-dns-firewall-admin.tf` — IAM policy `lab-dns-firewall-admin` and role `lab-dns-firewall-admin-role` (see "IAM role for DNS Firewall admins" below).
- `outputs.tf` — rule group ID and ARN, instance ID and public IP, admin role ARN.

## IAM role for DNS Firewall admins

The role `lab-dns-firewall-admin-role` can be assumed only by one IAM Identity Center (SSO) session: `arn:aws:sts::<AWS_ACCOUNT_ID>:assumed-role/<DNS_ADMIN_SSO_SESSION>` (`<permission-set role name>/<SSO user name>`, from `TF_VAR_DNS_ADMIN_SSO_SESSION` in HCP Terraform workspace `labs`). There is no MFA or external ID condition. The trust uses a role-session principal because that is the way to name one user; AWS prefers role principals where possible. If the permission set is re-provisioned and the role name changes, the trust must be updated. The account id (`var.AWS_ACCOUNT_ID`, from `TF_VAR_AWS_ACCOUNT_ID` in the HCP Terraform variable set `ACCOUNT_ID`, attached to workspace `labs`) is assumed to be the account that holds the SSO role. It carries the policy `lab-dns-firewall-admin`, scoped to this account and region:

- **Allowed:** create, read and delete rule groups; create, update, delete and list rules; tag and untag rule groups; read domain lists (needed to point a rule at a list) and list rule groups, domain lists and associations.
- **Not allowed (explicit deny):** `DisassociateFirewallRuleGroup`, `UpdateFirewallRuleGroupAssociation`, `AssociateFirewallRuleGroup` and `UpdateFirewallConfig`, so the firewall cannot be detached from the VPC or have its fail-open setting changed. Creating, changing or deleting domain lists is not granted either.
- **Limit of this policy:** an admin of the rules can still weaken filtering by deleting rules or changing a rule to `ALLOW`. Closing that needs more than this policy (for example a permissions boundary or an SCP).
- **Not verified:** the exact action names and resource types of the association and config actions. If the role gets an unexpected AccessDenied, a missing action is the first thing to check. If the SSO role is in a different account than this one, its permission set must also allow `sts:AssumeRole` on this role.

## Requirements

- Terraform `>= 1.7`, AWS provider `~> 6.0`, `random` provider `~> 3.0`.
- An existing launch template named `lab-public-ec2-use1-az1-lt` (looked up by name).
- AWS credentials (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`) set as environment variables in the HCP workspace. They also need IAM permissions to create the policy and role in `iam-dns-firewall-admin.tf`.
- An existing VPC with the `Name` tag `lab-vpc` (looked up by name, so the tag must be unique).

## Usage

```bash
terraform login
terraform init
terraform plan
terraform apply
```

Outputs: `firewall_rule_group_id`, `firewall_rule_group_arn`, `public_instance_id`, `public_instance_public_ip` (empty if the launch template does not assign a public IP), `dns_firewall_admin_role_arn`.

To validate locally without credentials: `terraform init -backend=false && terraform validate`.

## Testing

From an instance in the VPC (the VPC resolver, not a custom DNS server):

```bash
dig laitek.com
dig www.enlitic.com
dig mail.enlitic.com
dig www.google.com
dig www.giurgiuman.ro
dig ec2.us-east-1.amazonaws.com
dig example.org
```

Expected: every domain above resolves normally except `example.org`, which returns `NXDOMAIN` (as does any other domain that is not in the lists).

## Caveats

- The `deny-all` rule affects every query from `lab-vpc`, including AWS service endpoints, Amazon Linux repositories and EC2 internal hostnames. The `lab-dns-domains-aws` list is a best guess and has not been checked against what the instance really queries. It does not include, for example, `api.aws` (dual-stack and newer endpoints), reverse lookups (`in-addr.arpa`), `compute.internal` (other regions) or private hosted zone names. After the first apply, look in the query logs for blocked names and add what is missing. To recover quickly, remove the `deny-all` rule.
- The rule group is already associated with the live VPC, so the first apply converts the firewall in place: rules change from block/alert to allow one at a time and `deny-all` is created last. Check the plan first. To be safer, apply with the `deny-all` action set to `ALERT` and switch it to `BLOCK` once the query logs show nothing needed is denied.
- The instance in `public-ec2.tf` is not ordered after the firewall rules, so on a fresh apply it can boot while `deny-all` is active or being applied. It also uses the launch template version `$Latest`, which Terraform stores literally, so a new template version does not show up in the plan. The name suffix has only 256 values.
- By default DNS Firewall also checks the targets of CNAME redirections, so an allowed domain that points to a name outside the lists is blocked. Add the target to a list if that happens.
- The `*` catch-all list follows the walled-garden pattern in the AWS documentation but has not been tried against the API yet.
- The six rules write to the same rule group, so they are chained with `depends_on` to avoid concurrent-edit conflicts. This only orders creation. If you change several rules at once and hit a conflict, retry or run the apply with `-parallelism=1`.
- The association is not ordered after the rules, so on a fresh apply the VPC may briefly be associated with a partially populated rule group.
- Association priority must be between 100 and 9900, but `100` was rejected by AWS (`RSLVR-02017`, "reserved"), so `101` is used.
- Only queries sent to the VPC resolver are filtered. Clients using an external DNS server or DNS over HTTPS bypass the firewall.
- Query logs are kept for only 3 days. Whether the logs show the DNS Firewall action for blocked queries has not been verified yet: check the log entries after the first apply.
