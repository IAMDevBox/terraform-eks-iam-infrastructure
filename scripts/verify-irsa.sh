#!/bin/bash
# Verify IRSA setup for a service account
# Usage: ./scripts/verify-irsa.sh <namespace> <service-account>
set -euo pipefail

NAMESPACE="${1:-default}"
SA_NAME="${2:-default}"

echo "=== IRSA Verification for ${NAMESPACE}/${SA_NAME} ==="
echo ""

# Check annotation
ROLE_ARN=$(kubectl get serviceaccount "$SA_NAME" -n "$NAMESPACE" \
  -o jsonpath='{.metadata.annotations.eks\.amazonaws\.com/role-arn}' 2>/dev/null || echo "NOT SET")

echo "Role ARN annotation: $ROLE_ARN"

if [[ "$ROLE_ARN" == "NOT SET" ]]; then
  echo "ERROR: eks.amazonaws.com/role-arn annotation is missing."
  echo "Fix: kubectl annotate serviceaccount -n $NAMESPACE $SA_NAME eks.amazonaws.com/role-arn=<role-arn>"
  exit 1
fi

# Verify the IAM role exists
echo ""
echo "Checking IAM role..."
aws iam get-role --role-name "$(basename "$ROLE_ARN")" --query 'Role.RoleName' --output text

echo ""
echo "Trust policy:"
aws iam get-role --role-name "$(basename "$ROLE_ARN")" \
  --query 'Role.AssumeRolePolicyDocument' --output json

echo ""
echo "IRSA verification complete. Deploy a test pod to verify assume-role."
