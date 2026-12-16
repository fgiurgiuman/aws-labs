# EC2 instances built from existing launch templates.
# The subnet comes from each template's network interface; do not set
# subnet_id here, AWS rejects it together with template network interfaces.
locals {
  ec2_launch_templates = {
    "prod-data-ec2-use1-az1" = { template = "prod-data-ec2-use1-az1-lt", version = "$Latest" }
    "prod-app-ec2-use1-az1"  = { template = "prod-app-ec2-use1-az1-lt", version = "$Latest" }
  }
}

data "aws_launch_template" "ec2" {
  for_each = local.ec2_launch_templates

  name = each.value.template
}

resource "aws_instance" "this" {
  for_each = local.ec2_launch_templates

  launch_template {
    id      = data.aws_launch_template.ec2[each.key].id
    version = each.value.version
  }

  tags = {
    Name = each.key
  }
}
