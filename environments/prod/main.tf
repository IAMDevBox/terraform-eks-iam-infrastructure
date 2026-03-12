terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.23"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }

  backend "s3" {
    bucket         = "terraform-state-your-account-id"
    key            = "eks/prod.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "terraform-state-lock"
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Terraform   = "true"
      Environment = "prod"
      Project     = "eks-iam"
      ManagedBy   = "platform-team"
      Compliance  = "pci-dss"
    }
  }
}

module "eks" {
  source = "../../modules/eks-cluster"

  cluster_name       = var.cluster_name
  environment        = "prod"
  kubernetes_version = var.kubernetes_version
  vpc_id             = var.vpc_id
  subnet_ids         = var.subnet_ids
  private_subnet_ids = var.private_subnet_ids

  # Prod: private endpoint only — no public API access
  enable_public_access = false
  allowed_cidr_blocks  = []

  # Prod: larger nodes, HA configuration
  desired_capacity   = 3
  max_capacity       = 10
  min_capacity       = 3
  instance_types     = ["m5.xlarge"]
  log_retention_days = 365

  tags = {
    Environment = "prod"
    CostCenter  = "production"
    Compliance  = "pci-dss"
  }
}

module "microservice_irsa" {
  for_each = var.microservices

  source = "../../modules/irsa-role"

  cluster_name      = module.eks.cluster_name
  oidc_provider_arn = module.eks.oidc_provider_arn
  oidc_provider_url = module.eks.oidc_provider_url
  namespace         = each.value.namespace
  service_account   = each.value.service_account
  policy_arns       = each.value.policy_arns
}
