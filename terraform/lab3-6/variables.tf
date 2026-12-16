variable "AWS_ACCOUNT_ID_MGMT" {
  description = "Management AWS account ID the transit gateway is shared with through RAM. Set by TF_VAR_AWS_ACCOUNT_ID_MGMT from the HCP Terraform variable set ACCOUNT_ID_MGMT"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.AWS_ACCOUNT_ID_MGMT))
    error_message = "AWS_ACCOUNT_ID_MGMT must be a 12-digit AWS account ID."
  }
}

variable "vpc_name" {
  description = "Name tag of the existing VPC attached to the transit gateway."
  type        = string
  default     = "lab-vpc"
}

variable "attachment_subnet_names" {
  description = "Name tags of the subnets used by the transit gateway attachment (one per AZ)."
  type        = list(string)
  default     = ["lab-private-subnet-use1a", "lab-public-subnet-use1b"]
}

variable "prod_app_subnet_peer_cidr" {
  description = "IPv4 CIDR of prod-app-subnet-peer: routed to the transit gateway from lab-private-rt and allowed to ping through lab-ec2-general-egress-sg."
  type        = string
  default     = "172.16.20.0/26"
}

variable "AWS_ACCOUNT_ID" {
  description = "Lab AWS account ID. Set by TF_VAR_AWS_ACCOUNT_ID from the HCP Terraform variable set ACCOUNT_ID"
  type        = string

  validation {
    condition     = can(regex("^[0-9]{12}$", var.AWS_ACCOUNT_ID))
    error_message = "AWS_ACCOUNT_ID must be a 12-digit AWS account ID."
  }
}
