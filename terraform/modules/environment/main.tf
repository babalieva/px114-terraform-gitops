variable "env" {
  type = string
}

variable "vpc_cidr" {
  type = string
}

# Your laptop's identity in this account, so kubectl works
variable "admin_arn" {
  type = string
}

# Who may reach the Kubernetes API, for example your home IP
variable "api_public_access_cidrs" {
  type      = list(string)
  sensitive = true
}

locals {
  name = "projectx-${var.env}"
}

module "vpc" {
  source = "../vpc"

  name = local.name
  cidr = var.vpc_cidr
}

module "iam" {
  source = "../iam"

  cluster_name = local.name
}

module "eks" {
  source = "../eks"

  cluster_name            = local.name
  kubernetes_version      = "1.37"
  cluster_role_arn        = module.iam.cluster_role_arn
  node_role_arn           = module.iam.node_role_arn
  subnet_ids              = module.vpc.private_subnet_ids
  api_public_access_cidrs = var.api_public_access_cidrs

  node_instance_types = ["t3.medium"]
  node_desired_size   = 2
  node_min_size       = 1
  node_max_size       = 2
}

# One private PostgreSQL database per environment (PX-116)
module "database" {
  source = "../database"

  name                     = local.name
  vpc_id                   = module.vpc.vpc_id
  subnet_ids               = module.vpc.private_subnet_ids
  client_security_group_id = module.eks.cluster_security_group_id
}

# The pipeline creates the cluster, so give yourself access too
resource "aws_eks_access_entry" "admin" {
  cluster_name  = module.eks.cluster_name
  principal_arn = var.admin_arn
}

resource "aws_eks_access_policy_association" "admin" {
  cluster_name  = module.eks.cluster_name
  principal_arn = aws_eks_access_entry.admin.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}

# The small change we promote later: 7 days becomes 14
resource "aws_cloudwatch_log_group" "app" {
  name              = "/projectx/${var.env}/app"
  retention_in_days = 7
}

output "cluster_name" {
  value = module.eks.cluster_name
}

output "vpc_id" {
  value = module.vpc.vpc_id
}

output "database_address" {
  value = module.database.address
}

output "database_password_secret_arn" {
  value = module.database.password_secret_arn
}