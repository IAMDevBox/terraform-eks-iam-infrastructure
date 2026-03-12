variable "cluster_oidc_issuer_url" {
  description = "OIDC issuer URL from the EKS cluster (e.g., https://oidc.eks.us-east-1.amazonaws.com/id/XXXX)"
  type        = string
}

variable "oidc_provider_arn" {
  description = "ARN of the IAM OIDC provider (from eks-cluster module output)"
  type        = string
}

variable "role_name" {
  description = "Name of the IAM role to create"
  type        = string
}

variable "namespace" {
  description = "Kubernetes namespace of the service account"
  type        = string
}

variable "service_account_name" {
  description = "Kubernetes service account name"
  type        = string
}

variable "policy_arns" {
  description = "List of IAM policy ARNs to attach to the role"
  type        = list(string)
  default     = []
}

variable "inline_policy_json" {
  description = "Optional inline IAM policy JSON (for fine-grained permissions)"
  type        = string
  default     = null
}

variable "max_session_duration" {
  description = "Maximum session duration in seconds (3600-43200)"
  type        = number
  default     = 3600
}

variable "tags" {
  type    = map(string)
  default = {}
}
