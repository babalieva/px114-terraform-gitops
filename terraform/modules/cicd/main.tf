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

# Only the Dev account holds the shared image registry
variable "create_registry" {
  type    = bool
  default = false
}

# Accounts whose clusters may pull from the shared registry (used only where it is created)
variable "pull_account_ids" {
  type    = list(string)
  default = []
}

variable "registry_account_id" {
  type    = string
  default = "897021975553" # Dev
}

# This environment's EKS cluster (created by the infra root, which runs first)
variable "cluster_name" {
  type = string
}

locals {
  github   = "token.actions.githubusercontent.com"
  app_repo = "repo:babalieva@285319486/projectx-app@1490565327"
  repo_arn = "arn:aws:ecr:us-east-1:${var.registry_account_id}:repository/investment-app"

  # Dev pushes the release image; Staging and Production only read it
  push_actions = [
    "ecr:BatchCheckLayerAvailability",
    "ecr:InitiateLayerUpload",
    "ecr:UploadLayerPart",
    "ecr:CompleteLayerUpload",
    "ecr:PutImage",
    "ecr:BatchGetImage",
    "ecr:GetDownloadUrlForLayer",
    "ecr:DescribeImages",
  ]
  read_actions = [
    "ecr:BatchGetImage",
    "ecr:GetDownloadUrlForLayer",
    "ecr:DescribeImages",
  ]
}

# Reuse the GitHub OIDC provider this account already has (bootstrap / PX-110)
data "aws_iam_openid_connect_provider" "github" {
  url = "https://${local.github}"
}

# The one shared registry: the image is built once and every cluster pulls it
resource "aws_ecr_repository" "app" {
  count = var.create_registry ? 1 : 0

  name                 = "investment-app"
  image_tag_mutability = "IMMUTABLE" # a tag always points to the same image
  force_delete         = true        # lab: teardown can delete it with images inside

  image_scanning_configuration {
    scan_on_push = true
  }
}

# Let the Staging and Production accounts pull from it
resource "aws_ecr_repository_policy" "app" {
  count = var.create_registry ? 1 : 0

  repository = aws_ecr_repository.app[0].name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "PullFromOtherAccounts"
      Effect    = "Allow"
      Principal = { AWS = [for id in var.pull_account_ids : "arn:aws:iam::${id}:root"] }
      Action = [
        "ecr:BatchGetImage",
        "ecr:GetDownloadUrlForLayer",
        "ecr:BatchCheckLayerAvailability",
        "ecr:DescribeImages",
      ]
    }]
  })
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

# Dev: log in and push. Staging/Production: log in and read.
resource "aws_iam_role_policy" "app_delivery" {
  name = var.create_registry ? "ecr-push" : "ecr-read"
  role = aws_iam_role.app_delivery.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid      = "EcrLogin"
        Effect   = "Allow"
        Action   = ["ecr:GetAuthorizationToken"] # this action has no resource-level scope
        Resource = "*"
      },
      {
        Sid      = var.create_registry ? "PushReleaseImage" : "ReadReleaseImage"
        Effect   = "Allow"
        Action   = var.create_registry ? local.push_actions : local.read_actions
        Resource = local.repo_arn
      },
      {
        Sid      = "FindOwnCluster" # "aws eks update-kubeconfig" needs this to build a kubeconfig
        Effect   = "Allow"
        Action   = ["eks:DescribeCluster"]
        Resource = "arn:aws:eks:us-east-1:${data.aws_caller_identity.current.account_id}:cluster/${var.cluster_name}"
      }
    ]
  })
}

data "aws_caller_identity" "current" {}

# Let the app role into this environment's cluster (PX-116 promotion checks).
# No AWS access policy here: the only Kubernetes permissions come from the group,
# which the app's Helm chart binds to a read-only Role in its own namespace.
resource "aws_eks_access_entry" "app_delivery" {
  cluster_name      = var.cluster_name
  principal_arn     = aws_iam_role.app_delivery.arn
  kubernetes_groups = ["promotion-checkers"]
}

output "role_arn" {
  value = aws_iam_role.app_delivery.arn
}

output "image_repository" {
  value = "${var.registry_account_id}.dkr.ecr.us-east-1.amazonaws.com/investment-app"
}