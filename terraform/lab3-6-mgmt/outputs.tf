output "tgw_attachment_id" {
  description = "ID of the prod VPC attachment to the transit gateway"
  value       = aws_ec2_transit_gateway_vpc_attachment.prod.id
}

output "ec2_instance_ids" {
  description = "EC2 instance IDs keyed by instance name"
  value       = { for k, i in aws_instance.this : k => i.id }
}
