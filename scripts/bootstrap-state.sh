#!/bin/bash
#
# Bootstrap Terraform state backend (S3 + DynamoDB)
#
# Usage: ./bootstrap-state.sh [--region eu-central-1] [--account-id 123456789012]
#
# This script:
# - Creates an S3 bucket for Terraform state with versioning and encryption
# - Creates a DynamoDB table for state locking
# - Is idempotent (safe to run multiple times)
#
# Run this ONCE before running terraform init in any environment.

set -euo pipefail

# Defaults
REGION="${1:-eu-central-1}"
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --region "$REGION" --query Account --output text)

S3_BUCKET="petclinic-terraform-state-${AWS_ACCOUNT_ID}"
DYNAMODB_TABLE="petclinic-terraform-locks"

echo "=== Bootstrapping Terraform State Backend ==="
echo "Region: $REGION"
echo "AWS Account: $AWS_ACCOUNT_ID"
echo "S3 Bucket: $S3_BUCKET"
echo "DynamoDB Table: $DYNAMODB_TABLE"
echo ""

# Create S3 bucket if it doesn't exist
echo "[1/4] Creating S3 bucket..."
if aws s3api head-bucket --bucket "$S3_BUCKET" --region "$REGION" 2>/dev/null; then
  echo "✓ Bucket $S3_BUCKET already exists"
else
  if [ "$REGION" = "us-east-1" ]; then
    aws s3api create-bucket \
      --bucket "$S3_BUCKET" \
      --region "$REGION"
  else
    aws s3api create-bucket \
      --bucket "$S3_BUCKET" \
      --region "$REGION" \
      --create-bucket-configuration LocationConstraint="$REGION"
  fi
  echo "✓ Created bucket $S3_BUCKET"
fi

# Enable versioning
echo "[2/4] Enabling versioning on S3 bucket..."
aws s3api put-bucket-versioning \
  --bucket "$S3_BUCKET" \
  --versioning-configuration Status=Enabled \
  --region "$REGION"
echo "✓ Versioning enabled"

# Enable encryption
echo "[3/4] Enabling encryption on S3 bucket..."
aws s3api put-bucket-encryption \
  --bucket "$S3_BUCKET" \
  --server-side-encryption-configuration '{
    "Rules": [
      {
        "ApplyServerSideEncryptionByDefault": {
          "SSEAlgorithm": "AES256"
        }
      }
    ]
  }' \
  --region "$REGION"
echo "✓ Encryption enabled (AES256)"

# Block public access
echo "[4/4] Blocking all public access to S3 bucket..."
aws s3api put-public-access-block \
  --bucket "$S3_BUCKET" \
  --public-access-block-configuration \
    BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true \
  --region "$REGION"
echo "✓ Public access blocked"

# Create DynamoDB table if it doesn't exist
echo "[5/5] Creating DynamoDB table for locking..."
if aws dynamodb describe-table \
  --table-name "$DYNAMODB_TABLE" \
  --region "$REGION" 2>/dev/null; then
  echo "✓ Table $DYNAMODB_TABLE already exists"
else
  aws dynamodb create-table \
    --table-name "$DYNAMODB_TABLE" \
    --attribute-definitions AttributeName=LockID,AttributeType=S \
    --key-schema AttributeName=LockID,KeyType=HASH \
    --provisioned-throughput ReadCapacityUnits=5,WriteCapacityUnits=5 \
    --region "$REGION"
  echo "✓ Created table $DYNAMODB_TABLE"

  # Wait for table to be active
  aws dynamodb wait table-exists \
    --table-name "$DYNAMODB_TABLE" \
    --region "$REGION"
  echo "✓ Table is active"
fi

echo ""
echo "=== Bootstrap Complete ==="
echo ""
echo "Next steps:"
echo "1. Run: cd terraform/environments/dev"
echo "2. Run: terraform init"
echo ""
