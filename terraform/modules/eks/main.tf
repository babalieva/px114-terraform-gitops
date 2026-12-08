# EKS cluster with a managed node group and EKS managed add-ons.

resource "aws_eks_cluster" "this" {
  name     = var.cluster_name
  role_arn = var.cluster_role_arn
  version  = var.kubernetes_version

  # Skip the default self-managed add-ons (VPC CNI, CoreDNS, kube-proxy).
  # They are installed below as EKS managed add-ons instead, which EKS can
  # update and which Terraform tracks. Installing both would conflict.
  bootstrap_self_managed_addons = false

  # Access entries (the EKS API) decide who can use the cluster. The identity
  # that creates the cluster becomes its admin.
  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = true
  }

  vpc_config {
    subnet_ids              = var.subnet_ids
    endpoint_private_access = true

    # Public access lets kubectl reach the API from a laptop outside the VPC.
    # It is limited to the listed ranges; nodes use the private endpoint.
    endpoint_public_access = true
    public_access_cidrs    = var.api_public_access_cidrs
  }

  # Stay on standard support so an old version never moves to paid extended support.
  upgrade_policy {
    support_type = "STANDARD"
  }
}

# Add-ons the nodes need before they can become Ready:
# - vpc-cni gives each pod an IP address from the VPC subnets.
# - kube-proxy routes traffic sent to Kubernetes Services.
# Both run as DaemonSets, so they can be installed before any node exists.
# Without a version, EKS picks the default version for the cluster's Kubernetes version.
resource "aws_eks_addon" "vpc_cni" {
  cluster_name = aws_eks_cluster.this.name
  addon_name   = "vpc-cni"
}

resource "aws_eks_addon" "kube_proxy" {
  cluster_name = aws_eks_cluster.this.name
  addon_name   = "kube-proxy"
}

# Worker nodes: EC2 instances that EKS launches, joins to the cluster and
# replaces during upgrades. Terraform sets the size; EKS manages the instances.
resource "aws_eks_node_group" "default" {
  cluster_name    = aws_eks_cluster.this.name
  node_group_name = "${var.cluster_name}-default"
  node_role_arn   = var.node_role_arn
  subnet_ids      = var.subnet_ids

  # Amazon Linux 2023 image built by AWS for EKS. Its Kubernetes version
  # follows the cluster's.
  ami_type       = "AL2023_x86_64_STANDARD"
  capacity_type  = "ON_DEMAND"
  instance_types = var.node_instance_types

  scaling_config {
    desired_size = var.node_desired_size
    min_size     = var.node_min_size
    max_size     = var.node_max_size
  }

  # Replace one node at a time during upgrades.
  update_config {
    max_unavailable = 1
  }

  # Nodes stay NotReady until the VPC CNI is running, so create the
  # networking add-ons first. On destroy, the nodes are removed before them.
  depends_on = [
    aws_eks_addon.vpc_cni,
    aws_eks_addon.kube_proxy,
  ]
}

# CoreDNS runs as a Deployment, so its pods need nodes to run on. Installing
# it before the node group exists would leave the add-on stuck as degraded.
resource "aws_eks_addon" "coredns" {
  cluster_name = aws_eks_cluster.this.name
  addon_name   = "coredns"

  depends_on = [aws_eks_node_group.default]
}
