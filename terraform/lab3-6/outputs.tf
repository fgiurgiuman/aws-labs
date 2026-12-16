output "transit_gateway_id" {
  description = "ID of the transit gateway."
  value       = aws_ec2_transit_gateway.lab.id
}

output "transit_gateway_arn" {
  description = "ARN of the transit gateway."
  value       = aws_ec2_transit_gateway.lab.arn
}

output "resource_share_arn" {
  description = "ARN of the RAM resource share that shares the transit gateway."
  value       = aws_ram_resource_share.tgw.arn
}

output "vpc_attachment_id" {
  description = "ID of the lab-vpc transit gateway attachment."
  value       = aws_ec2_transit_gateway_vpc_attachment.lab.id
}
