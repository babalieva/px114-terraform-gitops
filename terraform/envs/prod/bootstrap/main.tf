terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region              = "us-east-1"
  profile             = "px-production"
  allowed_account_ids = ["793806954363"]
}

module "bootstrap" {
  source = "../../../modules/bootstrap"

  env                 = "prod"
  account_id          = "793806954363"
  github_environments = ["production-plan", "production"]
}

output "state_bucket" {
  value = module.bootstrap.state_bucket
}

output "role_arn" {
  value = module.bootstrap.role_arn
}
