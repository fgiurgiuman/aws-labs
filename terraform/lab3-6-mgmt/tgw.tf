# Existing network, created outside this project
data "aws_vpc" "prod" {
  filter {
    name   = "tag:Name"
    values = [var.vpc_name]
  }
}

data "aws_subnet" "attachment" {
  for_each = toset(var.attachment_subnet_names)

  vpc_id = data.aws_vpc.prod.id

  filter {
    name   = "tag:Name"
    values = [each.key]
  }
}

# The transit gateway is owned by another account and shared via AWS RAM.
# Owner tags are not visible here, so the TGW ID is derived from the ARN of
# the resource shared through the RAM resource share.
data "aws_ram_resource_share" "tgw" {
  name           = var.ram_share_name
  resource_owner = "OTHER-ACCOUNTS"
}

locals {
  # one() fails if the share holds no transit gateway or more than one
  tgw_arn = one([for a in data.aws_ram_resource_share.tgw.resource_arns : a if can(regex(":transit-gateway/tgw-", a))])
  tgw_id  = element(split("/", local.tgw_arn), 1)
}

resource "aws_ec2_transit_gateway_vpc_attachment" "prod" {
  transit_gateway_id = local.tgw_id
  vpc_id             = data.aws_vpc.prod.id
  subnet_ids         = [for s in data.aws_subnet.attachment : s.id]

  tags = {
    Name = "prod-vpc-lab-tgw-share-attachment"
  }
}

# Existing app route table, looked up by its Name tag
data "aws_route_table" "app" {
  vpc_id = data.aws_vpc.prod.id

  filter {
    name   = "tag:Name"
    values = ["prod-app-rt"]
  }
}

resource "aws_route" "app_to_peer" {
  route_table_id         = data.aws_route_table.app.id
  destination_cidr_block = var.peer_lab_private_subnet_cidr
  transit_gateway_id     = local.tgw_id

  # The VPC must be attached before a route can target the transit gateway.
  depends_on = [aws_ec2_transit_gateway_vpc_attachment.prod]
}
