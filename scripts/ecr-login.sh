#!/bin/bash
#
# Authenticate Docker to AWS ECR Private Registry
#
# Usage: ./scripts/ecr-login.sh [--region eu-central-1]

set -euo pipefail

REGION="eu-central-1"

# Parse arguments
while [[ $# -gt 0 ]]; do
  case $1 in
    --region)
      REGION="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done

echo "Authenticating Docker to ECR in region: $REGION"

AWS_ACCOUNT_ID=$(aws sts get-caller-identity --region "$REGION" --query Account --output text)
REGISTRY_URL="${AWS_ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"

aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REGISTRY_URL"

echo "✓ Successfully logged in to ECR: $REGISTRY_URL"
