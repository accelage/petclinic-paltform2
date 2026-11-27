#!/bin/bash
#
# Install AWS Load Balancer Controller on EKS via Helm
#
# Usage: ./scripts/install-lb-controller.sh [--cluster-name petclinic-dev] [--region eu-central-1] [--role-arn arn:aws:iam::...]

set -euo pipefail

CLUSTER_NAME="petclinic-dev"
REGION="eu-central-1"
ROLE_ARN=""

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
      echo "Usage: $0 [--cluster-name <name>] [--region <region>] [--role-arn <arn>]"
      exit 0
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done

if [ -z "$ROLE_ARN" ]; then
  echo "Error: --role-arn is required."
  exit 1
fi

echo "Updating kubeconfig for cluster $CLUSTER_NAME in $REGION..."
aws eks update-kubeconfig --name "$CLUSTER_NAME" --region "$REGION"

echo "Adding EKS chart repository to Helm..."
helm repo add eks https://aws.github.io/eks-charts
helm repo update

echo "Installing AWS Load Balancer Controller via Helm..."
helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller \
  --namespace kube-system \
  --set clusterName="$CLUSTER_NAME" \
  --set serviceAccount.create=true \
  --set serviceAccount.name="aws-load-balancer-controller" \
  --set serviceAccount.annotations."eks\.amazonaws\.com/role-arn"="$ROLE_ARN"

echo "✓ AWS Load Balancer Controller installed successfully!"
