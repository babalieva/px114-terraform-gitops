terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {
    bucket              = "projectx-prod-tfstate-793806954363"
    key                 = "infra/terraform.tfstate"
    region              = "us-east-1"
    encrypt             = true
    use_lockfile        = true
    allowed_account_ids = ["793806954363"]
  }
}

provider "aws" {
  region              = "us-east-1"
  allowed_account_ids = ["793806954363"]

  default_tags {
    tags = {
      Project     = "px114"
      Environment = "prod"
      ManagedBy   = "terraform"
    }
  }
}

variable "api_public_access_cidrs" {
  type      = list(string)
  sensitive = true
}

module "environment" {
  source = "../../../modules/environment"

  env                     = "prod"
  vpc_cidr                = "10.60.0.0/16"
  admin_arn               = "arn:aws:iam::793806954363:role/OrganizationAccountAccessRole"
  api_public_access_cidrs = var.api_public_access_cidrs
}

output "cluster_name" {
  value = module.environment.cluster_name
}

output "database_address" {
  value = module.environment.database_address
}

output "database_password_secret_arn" {
  value = module.environment.database_password_secret_arn
}