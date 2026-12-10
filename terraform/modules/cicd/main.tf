terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

variable "env" {
  type = string # dev, staging or prod
}

variable "github_environment" {
  type = string # the app repo's GitHub environment: dev, staging or production
}

locals {
  github   = "token.actions.githubusercontent.com"
  app_repo = "repo:babalieva@285319486/projectx-app@1490565327"
}

# Reuse the GitHub OIDC provider this account already has (bootstrap / PX-110)
data "aws_iam_openid_connect_provider" "github" {
  url = "https://${local.github}"
}

# Where the app images live in this account
resource "aws_ecr_repository" "app" {
  name                 = "projectx-app"
  image_tag_mutability = "IMMUTABLE" # a tag always points to the same image
  force_delete         = true        # lab: teardown can delete it with images inside

  image_scanning_configuration {
    scan_on_push = true
  }
}

# The role the app repo borrows. It trusts the app repo only, never the infra repo.
resource "aws_iam_role" "app_delivery" {
  name = "px115-app-delivery-${var.env}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = data.aws_iam_openid_connect_provider.github.arn }
      Condition = {
        StringEquals = {
          "${local.github}:aud" = "sts.amazonaws.com"
          "${local.github}:sub" = "${local.app_repo}:environment:${var.github_environment}"
        }
      }
    }]
  })
}

# Only what delivery needs: log in to ECR and push to this one repo
resource "aws_iam_role_policy" "app_delivery" {
  name = "ecr-push"
  role = aws_iam_role.app_delivery.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "EcrLogin"
        Effect   = "Allow"
        Action   = "ecr:GetAuthorizationToken" # this action has no resource-level scope
        Resource = "*"
      },
      {
        Sid    = "PushToAppRepoOnly"
        Effect = "Allow"
        Action = [
          "ecr:BatchCheckLayerAvailability",
          "ecr:InitiateLayerUpload",
          "ecr:UploadLayerPart",
          "ecr:CompleteLayerUpload",
          "ecr:PutImage",
          "ecr:BatchGetImage",
          "ecr:GetDownloadUrlForLayer"
        ]
        Resource = aws_ecr_repository.app.arn
      }
    ]
  })
}

output "role_arn" {
  value = aws_iam_role.app_delivery.arn
}

output "ecr_repository_url" {
  value = aws_ecr_repository.app.repository_url
}