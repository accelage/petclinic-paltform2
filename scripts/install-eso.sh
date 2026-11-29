#!/bin/bash
#
# Install External Secrets Operator (ESO) on EKS via Helm and apply base CRDs
#
# Usage:
#   ./scripts/install-eso.sh [env] [--cluster-name <name>] [--region <region>] [--role-arn <arn>]

set -euo pipefail

ENVIRONMENT="dev"
CLUSTER_NAME=""
REGION=""
ROLE_ARN=""

if [[ $# -gt 0 && "$1" != --* ]]; then
  ENVIRONMENT="$1"
  shift
fi

if [ "$ENVIRONMENT" = "prod" ]; then
  CLUSTER_NAME="${CLUSTER_NAME:-petclinic-prod}"
  REGION="${REGION:-us-east-1}"
else
  CLUSTER_NAME="${CLUSTER_NAME:-petclinic-dev}"
  REGION="${REGION:-eu-central-1}"
fi

while [[ $# -gt 0 ]]; do
  case $1 in
    --cluster-name)
      CLUSTER_NAME="$2"
      shift 2
      ;;
    --region)
      REGION="$2"
      shift 2
      ;;
    --role-arn)
      ROLE_ARN="$2"
      shift 2
      ;;
    --help|-h)
      echo "Usage: $0 [env] [--cluster-name <name>] [--region <region>] [--role-arn <arn>]"
      exit 0
      ;;
    *)
      echo "Error: Unknown option: $1"
      exit 1
      ;;
  esac
done

TF_DIR="terraform/environments/${ENVIRONMENT}"

if [ -z "$ROLE_ARN" ]; then
  if [ -d "$TF_DIR" ]; then
    echo "Fetching eso_role_arn from Terraform output in $TF_DIR..."
    ROLE_ARN=$(cd "$TF_DIR" && terraform output -raw eso_role_arn 2>/dev/null || echo "")
  fi
fi

if [ -z "$ROLE_ARN" ]; then
  echo "Error: --role-arn could not be found automatically or via Terraform output."
  exit 1
fi

echo "=== Installing External Secrets Operator ==="
echo "Environment:   $ENVIRONMENT"
echo "Cluster Name:  $CLUSTER_NAME"
echo "Region:        $REGION"
echo "Role ARN:      $ROLE_ARN"
echo ""

echo "Updating kubeconfig..."
aws eks update-kubeconfig --name "$CLUSTER_NAME" --region "$REGION"

echo "Adding External Secrets Helm repository..."
helm repo add external-secrets https://charts.external-secrets.io
helm repo update

echo "Installing External Secrets Operator via Helm..."
helm upgrade --install external-secrets external-secrets/external-secrets \
  --namespace external-secrets \
  --create-namespace \
  --set installCRDs=true \
  --set serviceAccount.create=true \
  --set serviceAccount.name="external-secrets-sa" \
  --set serviceAccount.annotations."eks\.amazonaws\.com/role-arn"="$ROLE_ARN"

echo "Waiting for External Secrets Operator pods to be ready..."
kubectl rollout status deployment/external-secrets -n external-secrets --timeout=120s
kubectl rollout status deployment/external-secrets-webhook -n external-secrets --timeout=120s
kubectl rollout status deployment/external-secrets-cert-controller -n external-secrets --timeout=120s

echo "Applying External Secrets custom resources (ClusterSecretStore and ExternalSecrets)..."
until kubectl apply -f k8s/base/external-secrets/; do
  echo "Waiting for External Secrets CRDs to be registered..."
  sleep 3
done

echo "✓ External Secrets Operator installed and configured successfully!"
