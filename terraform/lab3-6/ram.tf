resource "aws_ram_resource_share" "tgw" {
  name = "lab-tgw-share"

  # Needed if the target account is outside the AWS Organization (it then has to accept the invitation).
  allow_external_principals = true

  tags = {
    Name = "lab-tgw-share"
  }
}

resource "aws_ram_resource_association" "tgw" {
  resource_arn       = aws_ec2_transit_gateway.lab.arn
  resource_share_arn = aws_ram_resource_share.tgw.arn
}

resource "aws_ram_principal_association" "shared_account" {
  principal          = var.AWS_ACCOUNT_ID_MGMT
  resource_share_arn = aws_ram_resource_share.tgw.arn
}
