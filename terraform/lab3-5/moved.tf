# State follows the renames made when the rule group became an allow list.
moved {
  from = aws_route53_resolver_firewall_domain_list.blocked_laitek
  to   = aws_route53_resolver_firewall_domain_list.allowed_laitek
}

moved {
  from = aws_route53_resolver_firewall_rule.block_laitek
  to   = aws_route53_resolver_firewall_rule.allow_laitek
}

moved {
  from = aws_route53_resolver_firewall_domain_list.blocked_enlitic
  to   = aws_route53_resolver_firewall_domain_list.allowed_enlitic
}

moved {
  from = aws_route53_resolver_firewall_rule.block_enlitic
  to   = aws_route53_resolver_firewall_rule.allow_enlitic
}

moved {
  from = aws_route53_resolver_firewall_domain_list.blocked_google
  to   = aws_route53_resolver_firewall_domain_list.allowed_google
}

moved {
  from = aws_route53_resolver_firewall_rule.block_google
  to   = aws_route53_resolver_firewall_rule.allow_google
}

moved {
  from = aws_route53_resolver_firewall_domain_list.alert_giurgiuman
  to   = aws_route53_resolver_firewall_domain_list.allowed_giurgiuman
}

moved {
  from = aws_route53_resolver_firewall_rule.alert_giurgiuman
  to   = aws_route53_resolver_firewall_rule.allow_giurgiuman
}
