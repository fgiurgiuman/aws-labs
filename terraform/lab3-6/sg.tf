# Existing security groups (managed by lab-vpc-setup), looked up by group name
locals {
  ec2_sgs = {
    public  = "lab-public-ec2-sg"
    private = "lab-private-ec2-sg"
  }
}

data "aws_security_group" "ec2" {
  for_each = local.ec2_sgs

  vpc_id = data.aws_vpc.lab.id
  name   = each.value
}

# For ICMP rules, from_port is the ICMP type and to_port is the ICMP code.
resource "aws_vpc_security_group_ingress_rule" "icmp_echo_request" {
  for_each = local.ec2_sgs

  security_group_id = data.aws_security_group.ec2[each.key].id
  description       = "ICMP echo request from prod-app-subnet-peer"
  cidr_ipv4         = var.prod_app_subnet_peer_cidr
  ip_protocol       = "icmp"
  from_port         = 8
  to_port           = 0

  tags = {
    Name = "lab-${each.key}-icmp-echo-request-in"
  }
}

resource "aws_vpc_security_group_egress_rule" "icmp_echo_reply" {
  for_each = local.ec2_sgs

  security_group_id = data.aws_security_group.ec2[each.key].id
  description       = "ICMP echo reply to prod-app-subnet-peer"
  cidr_ipv4         = var.prod_app_subnet_peer_cidr
  ip_protocol       = "icmp"
  from_port         = 0
  to_port           = 0

  tags = {
    Name = "lab-${each.key}-icmp-echo-reply-out"
  }
}

resource "aws_vpc_security_group_ingress_rule" "app_8080_in" {
  for_each = local.ec2_sgs

  security_group_id = data.aws_security_group.ec2[each.key].id
  description       = "TCP 8080 from prod-app-subnet-peer"
  cidr_ipv4         = var.prod_app_subnet_peer_cidr
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080

  tags = {
    Name = "lab-${each.key}-tcp-8080-in"
  }
}

resource "aws_vpc_security_group_egress_rule" "app_8080_out" {
  for_each = local.ec2_sgs

  security_group_id = data.aws_security_group.ec2[each.key].id
  description       = "TCP 8080 to prod-app-subnet-peer"
  cidr_ipv4         = var.prod_app_subnet_peer_cidr
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080

  tags = {
    Name = "lab-${each.key}-tcp-8080-out"
  }
}
