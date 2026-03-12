output "role_arn" {
  description = "ARN of the IAM role for IRSA"
  value       = aws_iam_role.this.arn
}

output "role_name" {
  description = "Name of the IAM role for IRSA"
  value       = aws_iam_role.this.name
}

output "service_account_name" {
  description = "Kubernetes service account name"
  value       = var.service_account
}

output "namespace" {
  description = "Kubernetes namespace"
  value       = var.namespace
}
