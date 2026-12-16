terraform {
  required_version = ">= 1.3"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }

  cloud {

    organization = "TheLinuX"

    workspaces {
      name = "lab3-6-mgmt"
    }
  }
}

provider "aws" {
  region = var.region

  # Guard: refuse to run against any account other than management
  allowed_account_ids = [var.AWS_ACCOUNT_ID_MGMT]
}
