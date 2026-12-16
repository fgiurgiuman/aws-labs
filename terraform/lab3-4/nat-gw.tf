############################################
## NAT gateway
############################################

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "lab-nat-eip"
  }
}

resource "aws_nat_gateway" "this" {
  allocation_id = aws_eip.nat.id
  subnet_id     = data.aws_subnet.public.id

  tags = {
    Name = "lab-nat-gw"
  }
}

# lab-nfw-rt: default -> NAT gateway
resource "aws_route" "firewall_default_to_nat" {
  route_table_id         = aws_route_table.nfw.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.this.id
}