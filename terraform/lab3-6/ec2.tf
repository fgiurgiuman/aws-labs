# Existing launch templates, looked up by name
data "aws_launch_template" "private" {
  name = "lab-private-ec2-use1a"
}

data "aws_launch_template" "public" {
  name = "lab-public-ec2-use1a"
}

# The subnet, security groups and AMI come from the launch templates.
resource "aws_instance" "private" {
  launch_template {
    id      = data.aws_launch_template.private.id
    version = "$Latest"
  }

  tags = {
    Name = "lab-private-ec2"
  }
}

resource "aws_instance" "public" {
  launch_template {
    id      = data.aws_launch_template.public.id
    version = "$Latest"
  }

  tags = {
    Name = "lab-public-ec2-no-public-ip"
  }
}
