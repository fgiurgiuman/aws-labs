output "firewall_rule_group_id" {
  value = aws_route53_resolver_firewall_rule_group.blocked.id
}

output "firewall_rule_group_arn" {
  value = aws_route53_resolver_firewall_rule_group.blocked.arn
}

output "public_instance_id" {
  value = aws_instance.public.id
}

output "public_instance_public_ip" {
  value = aws_instance.public.public_ip
}

output "dns_firewall_admin_role_arn" {
  value = aws_iam_role.dns_firewall_admin.arn
}
