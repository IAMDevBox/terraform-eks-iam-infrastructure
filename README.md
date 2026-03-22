# terraform-eks-iam-infrastructure

Production-grade Terraform modules for provisioning AWS EKS clusters with secure IAM architecture — including IRSA (IAM Roles for Service Accounts), OIDC provider configuration, and least-privilege node policies.

> **Full Tutorial:** [Orchestrating Kubernetes and IAM with Terraform: A Comprehensive Guide](https://iamdevbox.com/posts/orchestrating-kubernetes-and-iam-with-terraform-a-comprehensive-guide/?utm_source=github&utm_medium=companion-repo&utm_campaign=terraform-eks-iam-infrastructure)

---

## What's Included

| File | Purpose |
|------|---------|
| `modules/eks-cluster/` | EKS cluster + control plane IAM role |
| `modules/eks-nodes/` | Managed node group + least-privilege IAM roles |
| `modules/irsa/` | OIDC provider + IRSA role factory (reusable module) |
| `modules/aws-load-balancer-controller/` | IRSA-enabled AWS LBC deployment |
| `environments/dev/` | Dev environment composition |
| `environments/prod/` | Production environment with tighter policies |
| `policies/` | Custom IAM JSON policies |
| `scripts/` | Helper scripts (kubeconfig, cleanup) |

---

## Architecture

```
Terraform
├── EKS Control Plane Role  ─── AmazonEKSClusterPolicy
├── Node Group IAM Role     ─── AmazonEKSWorkerNodePolicy
│                               AmazonEKS_CNI_Policy
│                               AmazonEC2ContainerRegistryReadOnly
├── OIDC Provider           ─── (Cluster OIDC issuer → AWS STS)
└── IRSA Roles (per app)    ─── AssumeRoleWithWebIdentity
    ├── aws-load-balancer-controller
    ├── cluster-autoscaler
    └── app-specific roles
```

IRSA replaces node-level AWS credentials with per-pod AWS identity. Each pod's service account is mapped to a dedicated IAM role — the pod can only access the AWS resources it explicitly needs.

---

## Quick Start

```bash
git clone https://github.com/IAMDevBox/terraform-eks-iam-infrastructure.git
cd terraform-eks-iam-infrastructure

# Deploy dev environment
cd environments/dev
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars with your values

terraform init
terraform plan
terraform apply
```

Configure kubectl:
```bash
aws eks update-kubeconfig --region us-east-1 --name $(terraform output -raw cluster_name)
```

---

## Prerequisites

- AWS CLI configured (`aws configure`)
- Terraform ≥ 1.5
- kubectl ≥ 1.28
- AWS account with permissions to create EKS, IAM, VPC resources

---

## Module Reference

### `modules/eks-cluster`

Creates an EKS cluster with:
- Dedicated IAM role (principle of least privilege for control plane)
- CloudWatch logging for audit, API server, authenticator, controller manager, scheduler
- Encryption at rest via customer-managed KMS key
- Private endpoint with public endpoint access restricted by CIDR

```hcl
module "eks_cluster" {
  source = "../../modules/eks-cluster"

  cluster_name    = "my-cluster"
  cluster_version = "1.31"
  vpc_id          = module.vpc.vpc_id
  subnet_ids      = module.vpc.private_subnet_ids

  # Restrict public API endpoint to your corporate CIDR
  public_access_cidrs = ["203.0.113.0/24"]

  tags = {
    Environment = "prod"
    Team        = "platform"
  }
}
```

### `modules/eks-nodes`

Creates managed node groups with:
- Separate IAM role per node group
- IMDSv2 required (prevents SSRF attacks stealing node credentials)
- Launch template with encrypted EBS volumes

```hcl
module "eks_nodes" {
  source = "../../modules/eks-nodes"

  cluster_name   = module.eks_cluster.cluster_name
  node_group_name = "general"
  instance_types  = ["m6i.large"]
  min_size        = 2
  max_size        = 10
  desired_size    = 3
}
```

### `modules/irsa`

Reusable factory for IRSA roles. Creates an IAM role trusted by a specific Kubernetes service account:

```hcl
module "irsa_s3_access" {
  source = "../../modules/irsa"

  cluster_oidc_issuer_url = module.eks_cluster.oidc_issuer_url
  role_name               = "my-app-s3-access"
  namespace               = "production"
  service_account_name    = "my-app"

  policy_arns = [aws_iam_policy.app_s3.arn]
}
```

---

## Security Hardening Applied

| Control | Implementation |
|---------|---------------|
| **No wildcard IAM policies** | All policies use explicit resource ARNs |
| **IMDSv2 required** | `http_tokens = required` on all node launch templates |
| **IRSA over node credentials** | Pods get dedicated roles, not inherited node permissions |
| **KMS encryption at rest** | EKS secrets encrypted with customer-managed KMS |
| **Private API endpoint** | Cluster API only accessible from VPC by default |
| **CloudWatch audit logs** | All 5 control plane log types enabled |
| **Least-privilege node roles** | Only 3 AWS-managed policies, no custom node-level policies |

---

## Common Errors and Fixes

### `InvalidParameter: The OIDC provider already exists`

The OIDC provider is cluster-scoped, not account-scoped. Each cluster gets its own OIDC issuer URL. If you see this, import the existing provider:

```bash
terraform import aws_iam_openid_connect_provider.eks arn:aws:iam::123456789012:oidc-provider/oidc.eks.us-east-1.amazonaws.com/id/EXAMPLED539D4633E53DE1B716D3041E
```

### `AccessDenied: sts:AssumeRoleWithWebIdentity`

Check three things:
1. OIDC provider URL in the trust policy matches the cluster (no trailing slash)
2. `sub` condition matches `system:serviceaccount:<namespace>:<service-account-name>` exactly
3. Service account has annotation `eks.amazonaws.com/role-arn: arn:aws:iam::...`

### `nodes failed to join: NodeCreationFailure`

Node IAM role is missing required policies. Run:
```bash
aws iam list-attached-role-policies --role-name <node-role-name>
```
Must include: `AmazonEKSWorkerNodePolicy`, `AmazonEKS_CNI_Policy`, `AmazonEC2ContainerRegistryReadOnly`.

---

## Related Resources on IAMDevBox

- [Orchestrating Kubernetes and IAM with Terraform: A Comprehensive Guide](https://iamdevbox.com/posts/orchestrating-kubernetes-and-iam-with-terraform-a-comprehensive-guide/?utm_source=github&utm_medium=companion-repo&utm_campaign=terraform-eks-iam-infrastructure)
- [Keycloak Docker Compose Production Setup Guide](https://iamdevbox.com/posts/keycloak-docker-compose-production-setup/?utm_source=github&utm_medium=companion-repo&utm_campaign=terraform-eks-iam-infrastructure)
- [OAuth 2.0 Authorization Code Flow with PKCE](https://iamdevbox.com/posts/oauth-authorization-code-flow-pkce/?utm_source=github&utm_medium=companion-repo&utm_campaign=terraform-eks-iam-infrastructure)
- [IAM Tools Comparison: Keycloak vs Auth0 vs Okta](https://iamdevbox.com/posts/iam-tools-comparison-complete-guide-to-identity-platforms/?utm_source=github&utm_medium=companion-repo&utm_campaign=terraform-eks-iam-infrastructure)
- [More IAM Tutorials and Tools → IAMDevBox.com](https://iamdevbox.com/?utm_source=github&utm_medium=companion-repo&utm_campaign=terraform-eks-iam-infrastructure)

---

## License

MIT License — free to use, modify, and distribute.
