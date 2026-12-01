#!/bin/bash
#
# Build and push Docker images for all 8 Petclinic microservices to ECR for ARM64 (Graviton t4g nodes).
# Uses Maven to build JARs, then docker buildx to build multi-arch/ARM64 images.
#
# Usage:
#   ./scripts/build-push-ecr.sh [OPTIONS]
#
# Options:
#   --app-repo  PATH    Path to spring-petclinic-microservices repo (default: ../spring-petclinic-microservices)
#   --region    REGION  AWS region (default: eu-central-1)
#   --env       ENV     Target environment: dev or prod (default: dev)
#   --tag       TAG     Image tag to push (default: v1.0.0)
#   --help              Show this help message and exit

set -euo pipefail

# Force Java 21 for Maven build
export JAVA_HOME="/c/Program Files/Eclipse Adoptium/jdk-21.0.13.10002-hotspot"
export PATH="$JAVA_HOME/bin:$PATH"

usage() {
  echo ""
  echo "Usage: $0 [OPTIONS]"
  echo ""
  echo "Options:"
  echo "  --app-repo  PATH    Path to spring-petclinic-microservices repo"
  echo "                      (default: ../spring-petclinic-microservices)"
  echo "  --region    REGION  AWS region (default: eu-central-1)"
  echo "  --env       ENV     Target environment: dev or prod (default: dev)"
  echo "  --tag       TAG     Image tag to push (default: v1.0.0)"
  echo "  --help              Show this help message and exit"
  echo ""
}

APP_REPO_DIR="../spring-petclinic-microservices"
REGION="eu-central-1"
ENVIRONMENT="dev"
TAG="v1.0.0"

while [[ $# -gt 0 ]]; do
  case $1 in
    --app-repo)
      APP_REPO_DIR="$2"
      shift 2
      ;;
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
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "Error: Unknown option: $1"
      usage
      exit 1
      ;;
  esac
done

if [ ! -d "$APP_REPO_DIR" ]; then
  echo "Error: Application repository not found at $APP_REPO_DIR"
  echo "Use --app-repo to specify the correct path."
  exit 1
fi

echo "=== Step 1: Building JARs with Maven in $APP_REPO_DIR (using Java 21) ==="
cd "$APP_REPO_DIR"
./mvnw -version
./mvnw clean package -DskipTests

AWS_ACCOUNT_ID=$(aws sts get-caller-identity --region "$REGION" --query Account --output text)
REGISTRY_PREFIX="${AWS_ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com/petclinic-${ENVIRONMENT}"

echo "=== Step 2: Logging in to ECR ==="
aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "${AWS_ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"

echo "=== Step 3: Setting up Docker Buildx ==="
docker buildx inspect petclinic-builder >/dev/null 2>&1 || docker buildx create --name petclinic-builder --use
docker buildx inspect --bootstrap

# Services: "service-name:maven-artifact-name:port"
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
  jar_search="spring-petclinic-${service}/target/${artifact}-*.jar"

  matching_jars=( $jar_search )
  if [ ${#matching_jars[@]} -eq 0 ] || [ ! -f "${matching_jars[0]}" ]; then
    echo "Warning: JAR for $service not found at $jar_search. Skipping."
    continue
  fi

  jar_file="${matching_jars[0]}"
  jar_base_name="$(basename "${jar_file%.jar}")"

  echo "Building and pushing $service (Tag: $TAG, Port: $port)..."

  docker buildx build \
    --platform linux/arm64 \
    --build-arg ARTIFACT_NAME="$jar_base_name" \
    --build-arg EXPOSED_PORT="$port" \
    -f docker/Dockerfile \
    "spring-petclinic-${service}/target" \
    -t "${REGISTRY_PREFIX}/${service}:${TAG}" \
    --push

  echo "✓ Pushed ${REGISTRY_PREFIX}/${service}:${TAG}"
done

echo ""
echo "=== All images built and pushed successfully! ==="
echo "Registry: ${REGISTRY_PREFIX}"
echo "Tag:      ${TAG}"
