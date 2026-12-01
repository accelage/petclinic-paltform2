#!/usr/bin/env bash
set -euo pipefail

# Helm validation script for Petclinic Platform
# Tests linting, template rendering, and client-side dry-run for all 8 services across dev and prod environments.

SERVICES=(
  "config-server"
  "discovery-server"
  "api-gateway"
  "customers-service"
  "visits-service"
  "vets-service"
  "genai-service"
  "admin-server"
)

ENVS=("dev" "prod")

CHART_PATH="helm/petclinic-service"
VALUES_DIR="helm-values"

# Parse arguments
TARGET_ENV=""
TARGET_SERVICE=""

while [[ $# -gt 0 ]]; do
  case $1 in
    --env)
      TARGET_ENV="$2"
      shift 2
      ;;
    --service)
      TARGET_SERVICE="$2"
      shift 2
      ;;
    *)
      echo "Unknown option: $1"
      exit 1
      ;;
  esac
done

# Filter lists if arguments provided
if [ -n "$TARGET_ENV" ]; then
  ENVS=("$TARGET_ENV")
fi

if [ -n "$TARGET_SERVICE" ]; then
  SERVICES=("$TARGET_SERVICE")
fi

echo "=========================================="
echo "Starting Helm Chart Validation"
echo "Chart: $CHART_PATH"
echo "Environments: ${ENVS[*]}"
echo "Services: ${SERVICES[*]}"
echo "=========================================="

FAILED=0

for env in "${ENVS[@]}"; do
  for service in "${SERVICES[@]}"; do
    RELEASE_NAME="${service}-${env}"
    VALUES_FILE="${VALUES_DIR}/${service}.yaml"
    ENV_VALUES_FILE="${VALUES_DIR}/${env}.yaml"

    if [ ! -f "$VALUES_FILE" ]; then
      echo "[-] Error: Values file not found: $VALUES_FILE"
      FAILED=$((FAILED + 1))
      continue
    fi

    if [ ! -f "$ENV_VALUES_FILE" ]; then
      echo "[-] Error: Environment values file not found: $ENV_VALUES_FILE"
      FAILED=$((FAILED + 1))
      continue
    fi

    echo ""
    echo "------------------------------------------"
    echo "Validating: $service ($env environment)"
    echo "------------------------------------------"

    # 1. Helm Lint
    echo "[1/3] Linting..."
    helm lint "$CHART_PATH" -f "$VALUES_FILE" -f "$ENV_VALUES_FILE" --quiet

    # 2. Helm Template
    echo "[2/3] Rendering templates..."
    RENDERED=$(helm template "$RELEASE_NAME" "$CHART_PATH" -f "$VALUES_FILE" -f "$ENV_VALUES_FILE")

    # 3. Kubectl Dry-Run
    echo "[3/3] Running kubectl apply --dry-run=client..."
    echo "$RENDERED" | kubectl apply --dry-run=client -f - --namespace "petclinic-${env}"

    echo "✓ Success: $service ($env)"
  done
done

echo ""
echo "=========================================="
if [ $FAILED -eq 0 ]; then
  echo "✅ All Helm validations passed successfully!"
  exit 0
else
  echo "❌ Validation failed with $FAILED error(s)."
  exit 1
fi
