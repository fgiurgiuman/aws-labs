# Existing network ACLs (managed by lab-vpc-setup, rules 100-130 there), looked up by their Name tag.
# The rules added here use numbers from 300.
data "aws_network_acls" "private" {
  vpc_id = data.aws_vpc.lab.id

  tags = {
    Name = "lab-private-nacl"
  }
}

data "aws_network_acls" "public" {
  vpc_id = data.aws_vpc.lab.id

  tags = {
    Name = "lab-public-nacl"
  }
}

locals {
  peer_cidr = var.prod_app_subnet_peer_cidr
  vpc_cidr  = data.aws_vpc.lab.cidr_block

  # lab-private-nacl: ephemeral TCP in from anywhere and ICMP echo reply in already exist; ephemeral TCP
  # out exists only to the VPC CIDR, so replies to the peer need their own rule. For ICMP, the type and
  # code are set and the ports are null.
  private_nacl_rules = {
    in-8080              = { egress = false, rule_number = 300, protocol = "tcp", cidr_block = local.peer_cidr, from_port = 8080, to_port = 8080, icmp_type = null, icmp_code = null }
    in-icmp-echo-request = { egress = false, rule_number = 310, protocol = "icmp", cidr_block = local.peer_cidr, from_port = null, to_port = null, icmp_type = 8, icmp_code = 0 }
    out-8080             = { egress = true, rule_number = 300, protocol = "tcp", cidr_block = local.peer_cidr, from_port = 8080, to_port = 8080, icmp_type = null, icmp_code = null }
    out-ephemeral        = { egress = true, rule_number = 310, protocol = "tcp", cidr_block = local.peer_cidr, from_port = 1024, to_port = 65535, icmp_type = null, icmp_code = null }
    out-icmp-echo-reply  = { egress = true, rule_number = 320, protocol = "icmp", cidr_block = local.peer_cidr, from_port = null, to_port = null, icmp_type = 0, icmp_code = 0 }
  }

  # lab-public-nacl: the transit gateway interface of lab-public-subnet-use1b sits in a public subnet, so
  # traffic between the peer and the VPC crosses this ACL in both directions (peer and VPC CIDRs).
  public_nacl_rules = {
    in-8080-peer              = { egress = false, rule_number = 300, protocol = "tcp", cidr_block = local.peer_cidr, from_port = 8080, to_port = 8080, icmp_type = null, icmp_code = null }
    in-8080-vpc               = { egress = false, rule_number = 310, protocol = "tcp", cidr_block = local.vpc_cidr, from_port = 8080, to_port = 8080, icmp_type = null, icmp_code = null }
    in-icmp-echo-request-peer = { egress = false, rule_number = 320, protocol = "icmp", cidr_block = local.peer_cidr, from_port = null, to_port = null, icmp_type = 8, icmp_code = 0 }
    in-icmp-echo-request-vpc  = { egress = false, rule_number = 330, protocol = "icmp", cidr_block = local.vpc_cidr, from_port = null, to_port = null, icmp_type = 8, icmp_code = 0 }
    out-8080-peer             = { egress = true, rule_number = 300, protocol = "tcp", cidr_block = local.peer_cidr, from_port = 8080, to_port = 8080, icmp_type = null, icmp_code = null }
    out-8080-vpc              = { egress = true, rule_number = 310, protocol = "tcp", cidr_block = local.vpc_cidr, from_port = 8080, to_port = 8080, icmp_type = null, icmp_code = null }
    out-ephemeral-peer        = { egress = true, rule_number = 320, protocol = "tcp", cidr_block = local.peer_cidr, from_port = 1024, to_port = 65535, icmp_type = null, icmp_code = null }
    out-ephemeral-vpc         = { egress = true, rule_number = 330, protocol = "tcp", cidr_block = local.vpc_cidr, from_port = 1024, to_port = 65535, icmp_type = null, icmp_code = null }
    out-icmp-echo-reply-peer  = { egress = true, rule_number = 340, protocol = "icmp", cidr_block = local.peer_cidr, from_port = null, to_port = null, icmp_type = 0, icmp_code = 0 }
    out-icmp-echo-reply-vpc   = { egress = true, rule_number = 350, protocol = "icmp", cidr_block = local.vpc_cidr, from_port = null, to_port = null, icmp_type = 0, icmp_code = 0 }
  }
}

resource "aws_network_acl_rule" "private" {
  for_each = local.private_nacl_rules

  network_acl_id = one(data.aws_network_acls.private.ids)
  egress         = each.value.egress
  rule_number    = each.value.rule_number
  rule_action    = "allow"
  protocol       = each.value.protocol
  cidr_block     = each.value.cidr_block
  from_port      = each.value.from_port
  to_port        = each.value.to_port
  icmp_type      = each.value.icmp_type
  icmp_code      = each.value.icmp_code
}

resource "aws_network_acl_rule" "public" {
  for_each = local.public_nacl_rules

  network_acl_id = one(data.aws_network_acls.public.ids)
  egress         = each.value.egress
  rule_number    = each.value.rule_number
  rule_action    = "allow"
  protocol       = each.value.protocol
  cidr_block     = each.value.cidr_block
  from_port      = each.value.from_port
  to_port        = each.value.to_port
  icmp_type      = each.value.icmp_type
  icmp_code      = each.value.icmp_code
}
