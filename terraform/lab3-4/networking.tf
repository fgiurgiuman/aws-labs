############################################
## Network, NACL
############################################

variable "vpc_name" {
  type    = string
  default = "lab-vpc"
}


data "aws_vpc" "lab" {
  filter {
    name   = "tag:Name"
    values = [var.vpc_name]
  }
}

# Existing public subnet where the NAT gateway is created; looked up by its Name tag
data "aws_subnet" "public" {
  vpc_id = data.aws_vpc.lab.id

  filter {
    name   = "tag:Name"
    values = ["lab-public-subnet-use1a"]
  }
}

# New subnet for the firewall endpoint, associated with the lab-nfw-rt route table.
resource "aws_subnet" "firewall" {
  vpc_id            = data.aws_vpc.lab.id
  cidr_block        = "172.16.17.0/26"
  availability_zone = "us-east-1a"

  tags = {
    Name = "lab-nfw-subnet-use1a"
  }
}

# The route 172.16.16.0/22 -> local (the VPC CIDR) is added automatically by AWS.
resource "aws_route_table" "nfw" {
  vpc_id = data.aws_vpc.lab.id

  tags = {
    Name = "lab-nfw-rt"
  }
}

resource "aws_route_table_association" "nfw" {
  subnet_id      = aws_subnet.firewall.id
  route_table_id = aws_route_table.nfw.id
}

# NACL for the firewall subnet: allows all IPv4 traffic, inbound and outbound.
resource "aws_network_acl" "nfw" {
  vpc_id     = data.aws_vpc.lab.id
  subnet_ids = [aws_subnet.firewall.id]

  ingress {
    rule_no    = 100
    action     = "allow"
    protocol   = "-1"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  egress {
    rule_no    = 100
    action     = "allow"
    protocol   = "-1"
    cidr_block = "0.0.0.0/0"
    from_port  = 0
    to_port    = 0
  }

  tags = {
    Name = "lab-nfw-nacl"
  }
}

resource "aws_cloudwatch_log_group" "alerts" {
  name              = "lab/nfw/alerts"
  retention_in_days = 3
}

resource "aws_cloudwatch_log_group" "flows" {
  name              = "lab/nfw/flows"
  retention_in_days = 3
}
