output "role_arn" {
  description = "ARN of the IRSA role — annotate your Kubernetes ServiceAccount with this"
  value       = aws_iam_role.irsa.arn
}

output "role_name" {
  description = "Name of the IRSA role"
  value       = aws_iam_role.irsa.name
}

output "service_account_annotation" {
  description = "kubectl annotation command to link the ServiceAccount to this IAM role"
  value       = "kubectl annotate serviceaccount -n ${var.namespace} ${var.service_account_name} eks.amazonaws.com/role-arn=${aws_iam_role.irsa.arn}"
}
