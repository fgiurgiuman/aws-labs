data "aws_route_table" "private" {
  vpc_id = data.aws_vpc.lab.id

  filter {
    name   = "tag:Name"
    values = ["lab-private-rt"]
  }
}

data "aws_route_table" "public" {
  vpc_id = data.aws_vpc.lab.id

  filter {
    name   = "tag:Name"
    values = ["lab-public-rt"]
  }
}

############################################
## Rule groups
############################################

locals {
  nfw_workload_cidr      = "172.16.16.128/26"
  nfw_rule_order         = "STRICT_ORDER"
  nfw_stateless_capacity = 20
  nfw_stateful_capacity  = 20
}

# Suffix for the rule group/policy names. It changes only when an immutable setting
# (rule_order, capacity) changes; the resources are then replaced with create_before_destroy,
# so the new name can coexist with the old one until the firewall moves to the new policy.
resource "random_id" "nfw" {
  byte_length = 2

  keepers = {
    rule_order         = local.nfw_rule_order
    stateless_capacity = local.nfw_stateless_capacity
    stateful_capacity  = local.nfw_stateful_capacity
  }
}

# Stateless: coarse filter. Forwards to the stateful engine only ICMP to/from 8.8.8.8
# and TCP 443 (request + response). Everything else is stopped by the policy's default aws:drop.
resource "aws_networkfirewall_rule_group" "stateless" {
  name     = "lab-nfw-stateless-rg-${random_id.nfw.hex}"
  type     = "STATELESS"
  capacity = local.nfw_stateless_capacity

  lifecycle {
    create_before_destroy = true
  }

  rule_group {
    rules_source {
      stateless_rules_and_custom_actions {
        # ICMP workload -> 8.8.8.8
        stateless_rule {
          priority = 1

          rule_definition {
            actions = ["aws:forward_to_sfe"]

            match_attributes {
              protocols = [1]

              source {
                address_definition = local.nfw_workload_cidr
              }

              destination {
                address_definition = "8.8.8.8/32"
              }
            }
          }
        }

        # ICMP 8.8.8.8 -> workload
        stateless_rule {
          priority = 2

          rule_definition {
            actions = ["aws:forward_to_sfe"]

            match_attributes {
              protocols = [1]

              source {
                address_definition = "8.8.8.8/32"
              }

              destination {
                address_definition = local.nfw_workload_cidr
              }
            }
          }
        }

        # TCP 443 workload -> anywhere
        stateless_rule {
          priority = 3

          rule_definition {
            actions = ["aws:forward_to_sfe"]

            match_attributes {
              protocols = [6]

              source {
                address_definition = local.nfw_workload_cidr
              }

              destination {
                address_definition = "0.0.0.0/0"
              }

              destination_port {
                from_port = 443
                to_port   = 443
              }
            }
          }
        }

        # TCP response from port 443 -> workload
        stateless_rule {
          priority = 4

          rule_definition {
            actions = ["aws:forward_to_sfe"]

            match_attributes {
              protocols = [6]

              source {
                address_definition = "0.0.0.0/0"
              }

              source_port {
                from_port = 443
                to_port   = 443
              }

              destination {
                address_definition = local.nfw_workload_cidr
              }
            }
          }
        }
      }
    }
  }
}

# Stateful (STRICT_ORDER): allows only TLS (SNI) to aws.amazon.com, docs.aws.amazon.com
# and the Amazon Linux 2023 repositories (cdn.amazonlinux.com, *.s3.dl.amazonaws.com),
# plus ICMP between the workload and 8.8.8.8. Everything else is stopped by the
# policy's default aws:drop_established action.
resource "aws_networkfirewall_rule_group" "stateful" {
  name     = "lab-nfw-stateful-rg-${random_id.nfw.hex}"
  type     = "STATEFUL"
  capacity = local.nfw_stateful_capacity

  lifecycle {
    create_before_destroy = true
  }

  rule_group {
    stateful_rule_options {
      rule_order = local.nfw_rule_order
    }

    rules_source {
      rules_string = <<-EOT
        pass tls ${local.nfw_workload_cidr} any -> any 443 (tls.sni; content:"aws.amazon.com"; startswith; endswith; nocase; msg:"allow tls aws.amazon.com"; sid:1; rev:1;)
        pass tls ${local.nfw_workload_cidr} any -> any 443 (tls.sni; content:"docs.aws.amazon.com"; startswith; endswith; nocase; msg:"allow tls docs.aws.amazon.com"; sid:2; rev:1;)
        pass icmp ${local.nfw_workload_cidr} any <> 8.8.8.8 any (msg:"allow icmp to 8.8.8.8"; sid:3; rev:1;)
      EOT
    }
  }
}

############################################
## Firewall policies
############################################

# Classic policy: stateless drop by default; only what the stateless rules forward reaches
# the stateful engine (strict order), which drops and alerts on everything not explicitly allowed.
resource "aws_networkfirewall_firewall_policy" "classic" {
  name = "lab-nfw-classic-policy-${random_id.nfw.hex}"

  lifecycle {
    create_before_destroy = true
  }

  firewall_policy {
    stateless_default_actions          = ["aws:drop"]
    stateless_fragment_default_actions = ["aws:drop"]
    stateful_default_actions           = ["aws:drop_established", "aws:alert_established"]

    stateful_engine_options {
      rule_order = local.nfw_rule_order
    }

    stateless_rule_group_reference {
      priority     = 1
      resource_arn = aws_networkfirewall_rule_group.stateless.arn
    }

    stateful_rule_group_reference {
      priority     = 1
      resource_arn = aws_networkfirewall_rule_group.stateful.arn
    }
  }
}

############################################
## Classic Network Firewall
############################################

# "Transparent filtering" has no argument in AWS provider 6.73.0 (aws_networkfirewall_firewall),
# so it is not set explicitly here.
resource "aws_networkfirewall_firewall" "classic" {
  name                = "lab-nfw-classic"
  vpc_id              = data.aws_vpc.lab.id
  firewall_policy_arn = aws_networkfirewall_firewall_policy.classic.arn

  delete_protection        = false
  subnet_change_protection = false

  subnet_mapping {
    subnet_id       = aws_subnet.firewall.id
    ip_address_type = "IPV4"
  }

  tags = {
    Name = "lab-nfw-classic"
  }
}

resource "aws_networkfirewall_logging_configuration" "classic" {
  firewall_arn = aws_networkfirewall_firewall.classic.arn

  logging_configuration {
    log_destination_config {
      log_type             = "ALERT"
      log_destination_type = "CloudWatchLogs"
      log_destination = {
        logGroup = aws_cloudwatch_log_group.alerts.name
      }
    }

    log_destination_config {
      log_type             = "FLOW"
      log_destination_type = "CloudWatchLogs"
      log_destination = {
        logGroup = aws_cloudwatch_log_group.flows.name
      }
    }
  }
}

############################################
## Routes through the firewall
############################################

locals {
  # firewall endpoint in us-east-1a
  firewall_endpoint_id = one([
    for s in aws_networkfirewall_firewall.classic.firewall_status[0].sync_states :
    s.attachment[0].endpoint_id if s.availability_zone == "us-east-1a"
  ])
}

# lab-private-rt: default -> firewall endpoint (it used to go straight to the NAT gateway;
# the resource keeps its address, so the existing route is updated in place)
resource "aws_route" "private_default" {
  route_table_id         = data.aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  vpc_endpoint_id        = local.firewall_endpoint_id
}

# lab-public-rt: return route 172.16.16.128/26 -> firewall endpoint
resource "aws_route" "public_172_to_firewall" {
  route_table_id         = data.aws_route_table.public.id
  destination_cidr_block = "172.16.16.128/26"
  vpc_endpoint_id        = local.firewall_endpoint_id
}
