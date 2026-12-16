terraform {
  required_version = ">= 1.7"

  cloud {
    organization = "TheLinuX"

    workspaces {
      name = "lab3-6"
    }
  }

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = "us-east-1"

  # Account guard: the provider refuses to run against any other account.
  allowed_account_ids = [var.AWS_ACCOUNT_ID]
}
