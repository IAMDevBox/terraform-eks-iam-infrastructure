#!/bin/bash
# Configure kubectl for the EKS cluster
# Usage: ./scripts/configure-kubectl.sh <cluster-name> <region>
set -euo pipefail

CLUSTER_NAME="${1:-}"
REGION="${2:-us-east-1}"

if [[ -z "$CLUSTER_NAME" ]]; then
  echo "Usage: $0 <cluster-name> [region]"
  exit 1
fi

echo "Configuring kubectl for cluster: $CLUSTER_NAME in $REGION"
aws eks update-kubeconfig --region "$REGION" --name "$CLUSTER_NAME"

echo ""
echo "Verifying connection..."
kubectl cluster-info
kubectl get nodes
