# Existing security groups (managed by prod-vpc-setup-mgmt), looked up by group name.
# They have no inbound rules and egress only for ICMP echo request, HTTP and HTTPS.
data "aws_security_group" "app" {
  vpc_id = data.aws_vpc.prod.id
  name   = "prod-app-ec2-sg"
}

data "aws_security_group" "data" {
  vpc_id = data.aws_vpc.prod.id
  name   = "prod-data-ec2-sg"
}

# Lab peer subnet <-> app tier (only prod-app-rt routes to the transit gateway).
# For ICMP rules, from_port is the ICMP type and to_port is the ICMP code.
resource "aws_vpc_security_group_ingress_rule" "icmp_echo_request" {
  security_group_id = data.aws_security_group.app.id
  description       = "ICMP echo request from the lab private subnet"
  cidr_ipv4         = var.peer_lab_private_subnet_cidr
  ip_protocol       = "icmp"
  from_port         = 8
  to_port           = 0

  tags = {
    Name = "prod-icmp-echo-request-in"
  }
}

resource "aws_vpc_security_group_egress_rule" "icmp_echo_reply" {
  security_group_id = data.aws_security_group.app.id
  description       = "ICMP echo reply to the lab private subnet"
  cidr_ipv4         = var.peer_lab_private_subnet_cidr
  ip_protocol       = "icmp"
  from_port         = 0
  to_port           = 0

  tags = {
    Name = "prod-icmp-echo-reply-out"
  }
}

resource "aws_vpc_security_group_ingress_rule" "tcp_8080" {
  security_group_id = data.aws_security_group.app.id
  description       = "TCP 8080 from the lab private subnet"
  cidr_ipv4         = var.peer_lab_private_subnet_cidr
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080

  tags = {
    Name = "prod-tcp-8080-in"
  }
}

resource "aws_vpc_security_group_egress_rule" "tcp_8080" {
  security_group_id = data.aws_security_group.app.id
  description       = "TCP 8080 to the lab private subnet"
  cidr_ipv4         = var.peer_lab_private_subnet_cidr
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080

  tags = {
    Name = "prod-tcp-8080-out"
  }
}

# TCP 8080 between the use1a app and data subnets: each group allows the other tier's subnet.
resource "aws_vpc_security_group_ingress_rule" "app_tcp_8080_from_data" {
  security_group_id = data.aws_security_group.app.id
  description       = "TCP 8080 from prod-data-subnet-use1a"
  cidr_ipv4         = var.data_subnet_use1a_cidr
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080

  tags = {
    Name = "prod-app-tcp-8080-in-data-use1a"
  }
}

resource "aws_vpc_security_group_egress_rule" "app_tcp_8080_to_data" {
  security_group_id = data.aws_security_group.app.id
  description       = "TCP 8080 to prod-data-subnet-use1a"
  cidr_ipv4         = var.data_subnet_use1a_cidr
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080

  tags = {
    Name = "prod-app-tcp-8080-out-data-use1a"
  }
}

resource "aws_vpc_security_group_ingress_rule" "data_tcp_8080_from_app" {
  security_group_id = data.aws_security_group.data.id
  description       = "TCP 8080 from prod-app-subnet-use1a"
  cidr_ipv4         = var.app_subnet_use1a_cidr
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080

  tags = {
    Name = "prod-data-tcp-8080-in-app-use1a"
  }
}

resource "aws_vpc_security_group_egress_rule" "data_tcp_8080_to_app" {
  security_group_id = data.aws_security_group.data.id
  description       = "TCP 8080 to prod-app-subnet-use1a"
  cidr_ipv4         = var.app_subnet_use1a_cidr
  ip_protocol       = "tcp"
  from_port         = 8080
  to_port           = 8080

  tags = {
    Name = "prod-data-tcp-8080-out-app-use1a"
  }
}
