# depends_on makes anything that uses these ARNs wait for the policy
# attachments too. That replaces the depends_on the cluster had in the flat
# version: the roles get their permissions before the cluster is created, and
# keep them until the cluster is deleted so EKS can remove the nodes it launched.

output "cluster_role_arn" {
  description = "ARN of the role the EKS control plane assumes"
  value       = aws_iam_role.cluster.arn
  depends_on  = [aws_iam_role_policy_attachment.cluster]
}

output "node_role_arn" {
  description = "ARN of the role the managed node group workers assume"
  value       = aws_iam_role.node.arn
  depends_on  = [aws_iam_role_policy_attachment.node]
}
