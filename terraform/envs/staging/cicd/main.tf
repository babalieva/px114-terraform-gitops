terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {
    bucket              = "projectx-staging-tfstate-626777121943"
    key                 = "cicd/terraform.tfstate"
    region              = "us-east-1"
    encrypt             = true
    use_lockfile        = true
    allowed_account_ids = ["626777121943"]
  }
}

provider "aws" {
  region              = "us-east-1"
  allowed_account_ids = ["626777121943"]

  default_tags {
    tags = {
      Project     = "px115"
      Environment = "staging"
      ManagedBy   = "terraform"
    }
  }
}

module "cicd" {
  source = "../../../modules/cicd"

  env                = "staging"
  github_environment = "staging"
}

output "app_delivery_role_arn" {
  value = module.cicd.role_arn
}

output "ecr_repository_url" {
  value = module.cicd.ecr_repository_url
}