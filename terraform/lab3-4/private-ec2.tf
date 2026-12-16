############################################
## Create an EC2 instance from a launch template
############################################

variable "launch_template_id" {
  type    = string
  default = "lt-0b6766dbcf12bb477"
}

resource "aws_instance" "from_lt" {
  # the subnet and security groups come from the launch template's network interface
  launch_template {
    id      = var.launch_template_id
    version = "$Latest"
  }

  tags = {
    Name = "lab3-4-ec2"
  }

  # tags changed outside Terraform (console, other tools) are not overwritten
  lifecycle {
    ignore_changes = [tags, tags_all]
  }
}

output "instance_id" {
  value = aws_instance.from_lt.id
}

output "private_ip" {
  value = aws_instance.from_lt.private_ip
}