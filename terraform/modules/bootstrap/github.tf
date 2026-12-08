variable "github_environments" {
  type = list(string)
}

# Dev already has this provider from PX-110, so it can be turned off there
variable "create_github_provider" {
  type    = bool
  default = true
}

locals {
  github       = "token.actions.githubusercontent.com"
  provider_arn = "arn:aws:iam::${var.account_id}:oidc-provider/${local.github}"
  repo         = "repo:babalieva@285319486/px114-terraform-gitops@1488950556"
}

# This account can check GitHub's ID card
resource "aws_iam_openid_connect_provider" "github" {
  count          = var.create_github_provider ? 1 : 0
  url            = "https://${local.github}"
  client_id_list = ["sts.amazonaws.com"]
}

# The role the pipeline borrows
resource "aws_iam_role" "terraform" {
  name       = "px114-terraform-${var.env}"
  depends_on = [aws_iam_openid_connect_provider.github]

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = local.provider_arn }
      Condition = {
        StringEquals = {
          "${local.github}:aud" = "sts.amazonaws.com"
          "${local.github}:sub" = [for e in var.github_environments : "${local.repo}:environment:${e}"]
        }
      }
    }]
  })
}

# Lab choice: full admin, because the pipeline creates VPC, EKS and IAM roles
resource "aws_iam_role_policy_attachment" "terraform" {
  role       = aws_iam_role.terraform.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

output "role_arn" {
  value = aws_iam_role.terraform.arn
}
