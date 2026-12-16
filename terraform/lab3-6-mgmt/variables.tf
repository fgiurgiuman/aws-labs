variable "region" {
  description = "AWS region of the existing prod VPC"
  type        = string
  default     = "us-east-1"
}

variable "AWS_ACCOUNT_ID_MGMT" {
  description = "Management AWS account ID the configuration is allowed to run against. Set by TF_VAR_AWS_ACCOUNT_ID_MGMT from the HCP Terraform variable set ACCOUNT_ID_MGMT"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.AWS_ACCOUNT_ID_MGMT))
    error_message = "AWS_ACCOUNT_ID_MGMT must be a 12-digit AWS account ID."
  }
}

variable "vpc_name" {
  description = "Name tag of the existing VPC to attach to the transit gateway"
  type        = string
  default     = "prod-vpc"
}

variable "attachment_subnet_names" {
  description = "Name tags of the existing subnets used for the transit gateway attachment (one per AZ, app subnets only)"
  type        = list(string)
  default     = ["prod-app-subnet-use1a", "prod-app-subnet-use1b"]
}

variable "ram_share_name" {
  description = "Name of the RAM resource share (shared with this account) that contains the lab-tgw-share transit gateway"
  type        = string
  default     = "lab-tgw-share"
}

variable "peer_lab_private_subnet_cidr" {
  description = "IPv4 CIDR of the peer lab private subnet: routed to the transit gateway from prod-app-rt and allowed ICMP echo and TCP 8080 in prod-app-ec2-sg, and TCP 8080 and ephemeral replies in prod-app-nacl"
  type        = string
  default     = "172.16.16.128/26"
}

variable "app_subnet_use1a_cidr" {
  description = "IPv4 CIDR of prod-app-subnet-use1a, allowed TCP 8080 in prod-data-ec2-sg and prod-data-nacl"
  type        = string
  default     = "172.16.20.0/26"
}

variable "data_subnet_use1a_cidr" {
  description = "IPv4 CIDR of prod-data-subnet-use1a, allowed TCP 8080 in prod-app-ec2-sg and prod-app-nacl (with ephemeral replies)"
  type        = string
  default     = "172.16.20.128/26"
}
