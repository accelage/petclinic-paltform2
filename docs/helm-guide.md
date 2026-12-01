# Helm Chart Guide — Petclinic Platform

**Last Updated:** 2026-11-30

## Purpose
This document provides instructions for managing the Petclinic Platform Helm charts. We use a single, generic Helm chart (`helm/petclinic-service/`) to deploy all 8 microservices, with configuration delegated to per-service and per-environment values files.

## Directory Structure

```
helm/petclinic-service/              # Generic Helm chart
helm-values/
├── {service}.yaml                   # Per-service config (ports, env vars)
├── dev.yaml                         # Dev environment overrides
└── prod.yaml                        # Prod environment overrides
```

## Values Hierarchy
ArgoCD merges values files in this order (last file wins):
1. `helm/petclinic-service/values.yaml` (Defaults)
2. `helm-values/{service}.yaml` (Service specific)
3. `helm-values/{env}.yaml` (Environment specific)

## How to Deploy (Validation)

### 1. Render and Validate
Before committing, validate templates and lint the chart for a specific service and environment:

```bash
# Lint the chart
helm lint helm/petclinic-service/ \
  -f helm-values/api-gateway.yaml \
  -f helm-values/dev.yaml

# Render templates
helm template petclinic helm/petclinic-service/ \
  -f helm-values/api-gateway.yaml \
  -f helm-values/dev.yaml
```

### 2. Full Environment Validation
Use the provided automation script to validate all 16 releases:

```bash
# Validate all services in dev
./scripts/validate-helm.sh --env dev

# Validate all services in prod
./scripts/validate-helm.sh --env prod
```

## Conventions

- **Generic Chart:** Do not modify the chart templates for service-specific logic. Use `helm-values/` files instead.
- **Image Tags:** Always use commit SHA tags. The CI pipeline updates these automatically in `helm-values/`.
- **Secrets:** Never store secrets in values files. Use `ExternalSecret` CRs in `k8s/base/external-secrets/`.
- **Startup Order:** Services rely on init containers defined in `helm-values/` to wait for Config Server and Discovery Server.

## Adding a New Service
1. Create `helm-values/{new-service}.yaml` defining the service port, image name, and init containers.
2. Add the service to the `scripts/validate-helm.sh` service list.
3. Validate using the script.
