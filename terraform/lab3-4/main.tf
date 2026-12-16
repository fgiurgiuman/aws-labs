terraform {
  required_version = ">= 1.7"

  cloud {
    organization = "TheLinuX"

    workspaces {
      name = "labs"
    }
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"
}

variable "vpc_id" {
  type    = string
  default = "vpc-045b4be25ed65f3bd"
}
