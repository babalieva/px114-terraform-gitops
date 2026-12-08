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
  profile             = "px-staging"
  allowed_account_ids = ["626777121943"]
}

module "bootstrap" {
  source = "../../../modules/bootstrap"

  env                 = "staging"
  account_id          = "626777121943"
  github_environments = ["staging"]
}

output "state_bucket" {
  value = module.bootstrap.state_bucket
}

output "role_arn" {
  value = module.bootstrap.role_arn
}
