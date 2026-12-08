variable "cluster_name" {
  description = "Name of the EKS cluster"
  type        = string
}

variable "kubernetes_version" {
  description = "Kubernetes version for the cluster"
  type        = string
}

variable "cluster_role_arn" {
  description = "ARN of the role the EKS control plane assumes"
  type        = string
}

variable "node_role_arn" {
  description = "ARN of the role the managed node group workers assume"
  type        = string
}

variable "subnet_ids" {
  description = "Subnets for the cluster network interfaces and nodes"
  type        = list(string)
}

variable "api_public_access_cidrs" {
  description = "CIDR ranges allowed to reach the public Kubernetes API endpoint"
  type        = list(string)
}

variable "node_instance_types" {
  description = "EC2 instance types for the managed node group"
  type        = list(string)
}

variable "node_desired_size" {
  description = "Number of worker nodes the node group starts with"
  type        = number
}

variable "node_min_size" {
  description = "Smallest number of worker nodes"
  type        = number
}

variable "node_max_size" {
  description = "Largest number of worker nodes"
  type        = number
}
