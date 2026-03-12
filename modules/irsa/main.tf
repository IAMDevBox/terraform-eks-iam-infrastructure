################################################################################
# IRSA (IAM Roles for Service Accounts) Module
# Reusable factory for pod-level AWS identity
# Full tutorial: https://iamdevbox.com/posts/orchestrating-kubernetes-and-iam-with-terraform-a-comprehensive-guide/
################################################################################

locals {
  oidc_provider_id = replace(var.cluster_oidc_issuer_url, "https://", "")
  account_id       = data.aws_caller_identity.current.account_id
}

data "aws_caller_identity" "current" {}

########################################
# Trust policy: allow only specific k8s service account to assume this role
########################################
data "aws_iam_policy_document" "irsa_trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_provider_id}:sub"
      # Format: system:serviceaccount:<namespace>:<service-account>
      values = ["system:serviceaccount:${var.namespace}:${var.service_account_name}"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_provider_id}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

########################################
# IAM Role for the service account
########################################
resource "aws_iam_role" "irsa" {
  name               = var.role_name
  assume_role_policy = data.aws_iam_policy_document.irsa_trust.json
  description        = "IRSA role for ${var.namespace}/${var.service_account_name}"

  # Enforce that this role can only be assumed via web identity (not sts:AssumeRole)
  max_session_duration = var.max_session_duration

  tags = merge(var.tags, {
    "eks.amazonaws.com/namespace"       = var.namespace
    "eks.amazonaws.com/serviceaccount"  = var.service_account_name
  })
}

########################################
# Attach policies
########################################
resource "aws_iam_role_policy_attachment" "irsa" {
  for_each = toset(var.policy_arns)

  policy_arn = each.value
  role       = aws_iam_role.irsa.name
}

########################################
# Inline policy (optional, for granular policies)
########################################
resource "aws_iam_role_policy" "irsa_inline" {
  count  = var.inline_policy_json != null ? 1 : 0
  name   = "${var.role_name}-inline"
  role   = aws_iam_role.irsa.id
  policy = var.inline_policy_json
}

########################################
# Kubernetes ServiceAccount annotation output
# Apply this annotation to allow the pod to assume the IAM role
########################################
# kubectl annotate serviceaccount -n <namespace> <name> \
#   eks.amazonaws.com/role-arn=<role_arn>
