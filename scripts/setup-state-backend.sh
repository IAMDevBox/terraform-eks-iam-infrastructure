#!/usr/bin/env bash
# Setup Terraform remote state backend (S3 + DynamoDB)
# Run once before your first terraform init

set -euo pipefail

AWS_REGION="${1:-us-east-1}"
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
BUCKET_NAME="terraform-state-${ACCOUNT_ID}"
TABLE_NAME="terraform-state-lock"

echo "🚀 Setting up Terraform state backend..."
echo "   Region:  ${AWS_REGION}"
echo "   Bucket:  ${BUCKET_NAME}"
echo "   Table:   ${TABLE_NAME}"

# Create S3 bucket for state
aws s3api create-bucket \
  --bucket "${BUCKET_NAME}" \
  --region "${AWS_REGION}" \
  $([ "${AWS_REGION}" != "us-east-1" ] && echo "--create-bucket-configuration LocationConstraint=${AWS_REGION}" || echo "")

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket "${BUCKET_NAME}" \
  --versioning-configuration Status=Enabled

# Enable server-side encryption
aws s3api put-bucket-encryption \
  --bucket "${BUCKET_NAME}" \
  --server-side-encryption-configuration '{
    "Rules": [{
      "ApplyServerSideEncryptionByDefault": {
        "SSEAlgorithm": "AES256"
      }
    }]
  }'

# Block all public access
aws s3api put-public-access-block \
  --bucket "${BUCKET_NAME}" \
  --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"

# Create DynamoDB table for state locking
aws dynamodb create-table \
  --table-name "${TABLE_NAME}" \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region "${AWS_REGION}"

echo "✅ State backend created!"
echo ""
echo "📋 Update backend config in environments/*/main.tf:"
echo "   bucket         = \"${BUCKET_NAME}\""
echo "   region         = \"${AWS_REGION}\""
echo "   dynamodb_table = \"${TABLE_NAME}\""
