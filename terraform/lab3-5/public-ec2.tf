data "aws_launch_template" "public_ec2" {
  name = "lab-public-ec2-use1-az1-lt"
}

# Two hex characters, generated once and kept in state (the name stays stable).
resource "random_id" "public_ec2" {
  byte_length = 1
}

# The subnet, security groups and AMI come from the launch template.
resource "aws_instance" "public" {
  launch_template {
    id      = data.aws_launch_template.public_ec2.id
    version = "$Latest"
  }

  tags = {
    Name = "public-ec2-${random_id.public_ec2.hex}"
  }
}
