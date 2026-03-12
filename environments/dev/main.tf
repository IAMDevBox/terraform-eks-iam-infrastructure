################################################################################
# Dev Environment — Composes all modules
# Full tutorial: https://iamdevbox.com/posts/orchestrating-kubernetes-and-iam-with-terraform-a-comprehensive-guide/
################################################################################

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }

  # Uncomment to use remote state (recommended for teams)
  # backend "s3" {
  #   bucket         = "my-terraform-state"
  #   key            = "eks/dev/terraform.tfstate"
  #   region         = "us-east-1"
  #   encrypt        = true
  #   dynamodb_table = "terraform-state-lock"
  # }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Environment = "dev"
      ManagedBy   = "terraform"
      Project     = var.project_name
    }
  }
}

########################################
# Data sources
########################################
data "aws_availability_zones" "available" {
  state = "available"
}

########################################
# VPC (minimal for dev — use existing VPC in prod)
########################################
module "vpc" {
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 5.0"

  name = "${var.project_name}-dev-vpc"
  cidr = "10.0.0.0/16"

  azs             = slice(data.aws_availability_zones.available.names, 0, 3)
  private_subnets = ["10.0.1.0/24", "10.0.2.0/24", "10.0.3.0/24"]
  public_subnets  = ["10.0.101.0/24", "10.0.102.0/24", "10.0.103.0/24"]

  enable_nat_gateway   = true
  single_nat_gateway   = true  # Cost-optimized for dev
  enable_dns_hostnames = true

  # Required tags for EKS subnet discovery
  private_subnet_tags = {
    "kubernetes.io/cluster/${local.cluster_name}" = "owned"
    "kubernetes.io/role/internal-elb"             = "1"
  }

  public_subnet_tags = {
    "kubernetes.io/cluster/${local.cluster_name}" = "owned"
    "kubernetes.io/role/elb"                      = "1"
  }
}

locals {
  cluster_name = "${var.project_name}-dev"
}

########################################
# EKS Cluster
########################################
module "eks_cluster" {
  source = "../../modules/eks-cluster"

  cluster_name        = local.cluster_name
  cluster_version     = "1.31"
  vpc_id              = module.vpc.vpc_id
  subnet_ids          = module.vpc.private_subnets
  enable_public_access = true
  # Restrict in prod — open for dev convenience
  public_access_cidrs = ["0.0.0.0/0"]
  log_retention_days  = 30  # Shorter retention for dev

  tags = { Environment = "dev" }
}

########################################
# Node Group
########################################
module "eks_nodes" {
  source = "../../modules/eks-nodes"

  cluster_name    = module.eks_cluster.cluster_name
  node_group_name = "general"
  subnet_ids      = module.vpc.private_subnets
  instance_types  = ["m6i.large"]
  min_size        = 1
  max_size        = 5
  desired_size    = 2
  kms_key_arn     = module.eks_cluster.kms_key_arn

  tags = { Environment = "dev" }
}

########################################
# Example IRSA: Cluster Autoscaler
########################################
module "irsa_cluster_autoscaler" {
  source = "../../modules/irsa"

  cluster_oidc_issuer_url = module.eks_cluster.oidc_issuer_url
  oidc_provider_arn       = module.eks_cluster.oidc_provider_arn
  role_name               = "${local.cluster_name}-cluster-autoscaler"
  namespace               = "kube-system"
  service_account_name    = "cluster-autoscaler"

  inline_policy_json = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "autoscaling:DescribeAutoScalingGroups",
          "autoscaling:DescribeAutoScalingInstances",
          "autoscaling:DescribeLaunchConfigurations",
          "autoscaling:DescribeScalingActivities",
          "autoscaling:DescribeTags",
          "ec2:DescribeInstanceTypes",
          "ec2:DescribeLaunchTemplateVersions"
        ]
        Resource = ["*"]
      },
      {
        Effect = "Allow"
        Action = [
          "autoscaling:SetDesiredCapacity",
          "autoscaling:TerminateInstanceInAutoScalingGroup"
        ]
        Resource = ["*"]
        Condition = {
          StringEquals = {
            "autoscaling:ResourceTag/kubernetes.io/cluster/${local.cluster_name}" = "owned"
          }
        }
      }
    ]
  })

  tags = { Environment = "dev" }
}
