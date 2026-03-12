# IRSA (IAM Roles for Service Accounts) module
# Creates a pod-level IAM role scoped to a specific Kubernetes service account.
# This follows least-privilege principles — pods only access what they need.
#
# Usage:
#   module "payment_service_irsa" {
#     source            = "./modules/irsa-role"
#     cluster_name      = module.eks.cluster_name
#     oidc_provider_arn = module.eks.oidc_provider_arn
#     oidc_provider_url = module.eks.oidc_provider_url
#     namespace         = "payments"
#     service_account   = "payment-sa"
#     policy_arns       = [aws_iam_policy.payment_db_access.arn]
#   }

data "aws_iam_policy_document" "assume_role" {
  statement {
    effect = "Allow"

    principals {
      type        = "Federated"
      identifiers = [var.oidc_provider_arn]
    }

    actions = ["sts:AssumeRoleWithWebIdentity"]

    condition {
      test     = "StringEquals"
      variable = "${replace(var.oidc_provider_url, "https://", "")}:sub"
      values   = ["system:serviceaccount:${var.namespace}:${var.service_account}"]
    }

    condition {
      test     = "StringEquals"
      variable = "${replace(var.oidc_provider_url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "this" {
  name               = "eks-irsa-${var.cluster_name}-${var.namespace}-${var.service_account}"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json

  tags = merge(
    var.tags,
    {
      KubernetesNamespace    = var.namespace
      KubernetesServiceAccount = var.service_account
    }
  )
}

resource "aws_iam_role_policy_attachment" "this" {
  for_each = toset(var.policy_arns)

  role       = aws_iam_role.this.name
  policy_arn = each.value
}

# Kubernetes ServiceAccount annotated with the IAM role ARN
resource "kubernetes_service_account" "this" {
  count = var.create_k8s_service_account ? 1 : 0

  metadata {
    name      = var.service_account
    namespace = var.namespace

    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.this.arn
    }

    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}
