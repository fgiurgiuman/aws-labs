resource "aws_ec2_transit_gateway" "lab" {
  description = "Lab transit gateway"

  # Attachments are associated with, and propagate to, the default route table.
  default_route_table_association = "enable"
  default_route_table_propagation = "enable"
  dns_support                     = "enable"
  vpn_ecmp_support                = "enable"

  tags = {
    Name = "lab-tgw"
  }
}

# Existing VPC and subnets, looked up by their Name tag
data "aws_vpc" "lab" {
  filter {
    name   = "tag:Name"
    values = [var.vpc_name]
  }
}

data "aws_subnet" "attachment" {
  for_each = toset(var.attachment_subnet_names)

  vpc_id = data.aws_vpc.lab.id

  filter {
    name   = "tag:Name"
    values = [each.key]
  }
}

resource "aws_ec2_transit_gateway_vpc_attachment" "lab" {
  transit_gateway_id = aws_ec2_transit_gateway.lab.id
  vpc_id             = data.aws_vpc.lab.id
  subnet_ids         = [for s in data.aws_subnet.attachment : s.id]

  tags = {
    Name = "lab-vpc-tgw-attachment"
  }
}

# Existing private route table, looked up by its Name tag
data "aws_route_table" "private" {
  vpc_id = data.aws_vpc.lab.id

  filter {
    name   = "tag:Name"
    values = ["lab-private-rt"]
  }
}

resource "aws_route" "private_to_prod_app_subnet_peer" {
  route_table_id         = data.aws_route_table.private.id
  destination_cidr_block = var.prod_app_subnet_peer_cidr
  transit_gateway_id     = aws_ec2_transit_gateway.lab.id

  # The VPC must be attached before a route can target the transit gateway.
  depends_on = [aws_ec2_transit_gateway_vpc_attachment.lab]
}
