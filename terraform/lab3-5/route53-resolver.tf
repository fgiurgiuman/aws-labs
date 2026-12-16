resource "aws_cloudwatch_log_group" "dns_firewall" {
  name              = "/route53resolver/lab-dns-firewall"
  retention_in_days = 3
}

resource "aws_route53_resolver_query_log_config" "lab" {
  name            = "lab-route53resolver-query-logs"
  destination_arn = aws_cloudwatch_log_group.dns_firewall.arn
}

resource "aws_route53_resolver_query_log_config_association" "lab" {
  resolver_query_log_config_id = aws_route53_resolver_query_log_config.lab.id
  resource_id                  = data.aws_vpc.lab.id
}
