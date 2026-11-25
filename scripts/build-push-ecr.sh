#!/bin/bash
#
# Build and push Docker images for all 8 Petclinic microservices to ECR for ARM64 (Graviton t4g nodes).
# Uses Maven to build JARs, then docker buildx to build multi-arch/ARM64 images.
#
# Usage: ./scripts/build-push-ecr.sh [--region eu-central-1] [--env dev] [--tag v1.0.0]

set -euo pipefail

REGION="eu-central-1"
ENVIRONMENT="dev"
TAG="v1.0.0"

while [[ $# -gt 0 ]]; do
  case $1 in
    --region)
      REGION="$2"
      shift 2
      ;;
    --env)
      ENVIRONMENT="$2"
      shift 2
      ;;
    --tag)
      TAG="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done

APP_REPO_DIR="../spring-petclinic-microservices"
if [ ! -d "$APP_REPO_DIR" ]; then
  echo "Error: Application repository not found at $APP_REPO_DIR"
  exit 1
fi

echo "=== Step 1: Building JARs with Maven in $APP_REPO_DIR ==="
cd "$APP_REPO_DIR"
./mvnw clean package -DskipTests

AWS_ACCOUNT_ID=$(aws sts get-caller-identity --region "$REGION" --query Account --output text)
REGISTRY_PREFIX="${AWS_ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com/petclinic-${ENVIRONMENT}"

echo "=== Step 2: Logging in to ECR ==="
aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "${AWS_ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"

echo "=== Step 3: Setting up Docker Buildx ==="
docker buildx inspect petclinic-builder >/dev/null 2>&1 || docker buildx create --name petclinic-builder --use
docker buildx inspect --bootstrap

# Services and their respective artifact names and ports
SERVICES=(
  "config-server:spring-petclinic-config-server:8888"
  "discovery-server:spring-petclinic-discovery-server:8761"
  "api-gateway:spring-petclinic-api-gateway:8080"
  "customers-service:spring-petclinic-customers-service:8081"
  "visits-service:spring-petclinic-visits-service:8082"
  "vets-service:spring-petclinic-vets-service:8083"
  "genai-service:spring-petclinic-genai-service:8084"
  "admin-server:spring-petclinic-admin-server:9090"
)

echo "=== Step 4: Building and pushing linux/arm64 images via docker buildx ==="
for item in "${SERVICES[@]}"; do
  IFS=':' read -r service artifact port <<< "$item"
  jar_path="$service/target/$artifact-*.jar"

  if ! ls $jar_path 1>/dev/null 2>&1; then
    echo "Warning: JAR for $service not found at $jar_path. Skipping."
    continue
  fi

  echo "Building and pushing $service (Tag: $TAG, Port: $port)..."

  jar_file=$(basename $(ls $jar_path))
  jar_base_name="${jar_file%.jar}"

  docker buildx build \
    --platform linux/arm64 \
    --build-arg ARTIFACT_NAME="$jar_base_name" \
    --build-arg EXPOSED_PORT="$port" \
    -f docker/Dockerfile \
    "$service/target" \
    -t "${REGISTRY_PREFIX}/${service}:${TAG}" \
    --push

  echo "✓ Successfully pushed ${REGISTRY_PREFIX}/${service}:${TAG}"
done

echo "=== All images built and pushed successfully! ==="
