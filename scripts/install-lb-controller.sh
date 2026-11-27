#!/bin/bash
#
# Install AWS Load Balancer Controller on EKS via Helm
#
# Usage:
#   ./scripts/install-lb-controller.sh [env] [--cluster-name <name>] [--region <region>] [--role-arn <arn>] [--vpc-id <vpc-id>]

set -euo pipefail

ENVIRONMENT="dev"
CLUSTER_NAME=""
REGION=""
ROLE_ARN=""
VPC_ID=""

# Check if first argument is a positional environment name (dev or prod)
if [[ $# -gt 0 && "$1" != --* ]]; then
  ENVIRONMENT="$1"
  shift
fi

# Set defaults based on environment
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
    --vpc-id)
      VPC_ID="$2"
      shift 2
      ;;
    --help|-h)
      echo "Usage: $0 [env] [--cluster-name <name>] [--region <region>] [--role-arn <arn>] [--vpc-id <vpc-id>]"
      echo "Example: $0 dev"
      exit 0
      ;;
    *)
      echo "Error: Unknown option: $1"
      exit 1
      ;;
  esac
done

TF_DIR="terraform/environments/${ENVIRONMENT}"

# If ROLE_ARN is not provided, fetch it from Terraform output
if [ -z "$ROLE_ARN" ]; then
  if [ -d "$TF_DIR" ]; then
    echo "Fetching lb_controller_role_arn from Terraform output in $TF_DIR..."
    ROLE_ARN=$(cd "$TF_DIR" && terraform output -raw lb_controller_role_arn 2>/dev/null || echo "")
  fi
fi

if [ -z "$ROLE_ARN" ]; then
  echo "Error: --role-arn could not be found automatically or via Terraform output."
  exit 1
fi

# If VPC_ID is not provided, fetch it from Terraform output
if [ -z "$VPC_ID" ]; then
  if [ -d "$TF_DIR" ]; then
    echo "Fetching vpc_id from Terraform output in $TF_DIR..."
    VPC_ID=$(cd "$TF_DIR" && terraform output -raw vpc_id 2>/dev/null || echo "")
  fi
fi

if [ -z "$VPC_ID" ]; then
  echo "Error: --vpc_id could not be found automatically or via Terraform output."
  exit 1
fi

echo "=== Installing AWS Load Balancer Controller ==="
echo "Environment:   $ENVIRONMENT"
echo "Cluster Name:  $CLUSTER_NAME"
echo "Region:        $REGION"
echo "VPC ID:        $VPC_ID"
echo "Role ARN:      $ROLE_ARN"
echo ""

echo "Updating kubeconfig for cluster $CLUSTER_NAME in $REGION..."
aws eks update-kubeconfig --name "$CLUSTER_NAME" --region "$REGION"

echo "Adding EKS chart repository to Helm..."
helm repo add eks https://aws.github.io/eks-charts
helm repo update

echo "Installing/Upgrading AWS Load Balancer Controller via Helm..."
helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  --namespace kube-system \
  --set clusterName="$CLUSTER_NAME" \
  --set region="$REGION" \
  --set vpcId="$VPC_ID" \
  --set serviceAccount.create=true \
  --set serviceAccount.name="aws-load-balancer-controller" \
  --set serviceAccount.annotations."eks\.amazonaws\.com/role-arn"="$ROLE_ARN"

echo "✓ AWS Load Balancer Controller installed successfully with explicit VPC ID!"
