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
  profile             = "default"
  allowed_account_ids = ["897021975553"]
}

module "bootstrap" {
  source = "../../../modules/bootstrap"

  env                    = "dev"
  account_id             = "897021975553"
  github_environments    = ["dev"]
  create_github_provider = false
}

output "state_bucket" {
  value = module.bootstrap.state_bucket
}

output "role_arn" {
  value = module.bootstrap.role_arn
}
