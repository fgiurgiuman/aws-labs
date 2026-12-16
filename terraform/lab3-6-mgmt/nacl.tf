# Existing network ACLs (managed by prod-vpc-setup-mgmt), looked up by their Name tag.
# Rule numbers 100-130 are used there, so the rules below use 300+.
data "aws_network_acls" "app" {
  vpc_id = data.aws_vpc.prod.id

  tags = {
    Name = "prod-app-nacl"
  }
}

data "aws_network_acls" "data" {
  vpc_id = data.aws_vpc.prod.id

  tags = {
    Name = "prod-data-nacl"
  }
}

# NACLs are stateless. The app NACL allows inbound ephemeral TCP from anywhere but has no outbound
# ephemeral rule, so replies to the peer and data subnets are allowed explicitly (egress 320/330).
# TCP 8080 with the lab peer subnet
resource "aws_network_acl_rule" "app_8080_in" {
  network_acl_id = one(data.aws_network_acls.app.ids)
  rule_number    = 300
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.peer_lab_private_subnet_cidr
  from_port      = 8080
  to_port        = 8080
}

resource "aws_network_acl_rule" "app_8080_out" {
  network_acl_id = one(data.aws_network_acls.app.ids)
  rule_number    = 300
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.peer_lab_private_subnet_cidr
  from_port      = 8080
  to_port        = 8080
}

resource "aws_network_acl_rule" "app_ephemeral_out_peer" {
  network_acl_id = one(data.aws_network_acls.app.ids)
  rule_number    = 320
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.peer_lab_private_subnet_cidr
  from_port      = 1024
  to_port        = 65535
}

# TCP 8080 between the app subnet and the use1a data subnet
resource "aws_network_acl_rule" "data_8080_in" {
  network_acl_id = one(data.aws_network_acls.app.ids)
  rule_number    = 310
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.data_subnet_use1a_cidr
  from_port      = 8080
  to_port        = 8080
}

resource "aws_network_acl_rule" "data_8080_out" {
  network_acl_id = one(data.aws_network_acls.app.ids)
  rule_number    = 310
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.data_subnet_use1a_cidr
  from_port      = 8080
  to_port        = 8080
}

resource "aws_network_acl_rule" "app_ephemeral_out_data" {
  network_acl_id = one(data.aws_network_acls.app.ids)
  rule_number    = 330
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.data_subnet_use1a_cidr
  from_port      = 1024
  to_port        = 65535
}

# TCP 8080 between the data subnet and the use1a app subnet. Ephemeral rules for the replies
# already exist on this ACL (in from anywhere, out to the VPC CIDR).
resource "aws_network_acl_rule" "data_nacl_8080_in" {
  network_acl_id = one(data.aws_network_acls.data.ids)
  rule_number    = 300
  egress         = false
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.app_subnet_use1a_cidr
  from_port      = 8080
  to_port        = 8080
}

resource "aws_network_acl_rule" "data_nacl_8080_out" {
  network_acl_id = one(data.aws_network_acls.data.ids)
  rule_number    = 300
  egress         = true
  protocol       = "tcp"
  rule_action    = "allow"
  cidr_block     = var.app_subnet_use1a_cidr
  from_port      = 8080
  to_port        = 8080
}
