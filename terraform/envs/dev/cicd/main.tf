terraform {
  required_version = ">= 1.10"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  backend "s3" {
    bucket              = "projectx-dev-tfstate-897021975553"
    key                 = "cicd/terraform.tfstate"
    region              = "us-east-1"
    encrypt             = true
    use_lockfile        = true
    allowed_account_ids = ["897021975553"]
  }
}

provider "aws" {
  region              = "us-east-1"
  allowed_account_ids = ["897021975553"]

  default_tags {
    tags = {
      Project     = "px115"
      Environment = "dev"
      ManagedBy   = "terraform"
    }
  }
}

module "cicd" {
  source = "../../../modules/cicd"

  env                = "dev"
  github_environment = "dev"
  cluster_name       = "projectx-dev"

  # The shared registry lives here; Staging and Production pull from it
  create_registry  = true
  pull_account_ids = ["626777121943", "793806954363"]
}

output "app_delivery_role_arn" {
  value = module.cicd.role_arn
}

output "image_repository" {
  value = module.cicd.image_repository
}