# Rollback Runbook — Petclinic Platform

**Last Updated:** 2026-11-30

## Purpose
This runbook defines the standard operating procedure for rolling back a deployment in the Petclinic Platform. Because we use **ArgoCD GitOps**, rollbacks are performed via Git history or the ArgoCD interface, never by running `kubectl rollout undo` directly on the cluster (otherwise ArgoCD self-heal will overwrite it).

---

## Scenario 1: Quick Rollback via Git (Recommended)

When a bad image tag was committed and deployed via ArgoCD, revert the commit in `helm-values/`.

### Steps:
1. Identify the previous stable commit SHA or image tag:
   ```bash
   git log --oneline helm-values/
   ```
2. Revert the bad commit or check out the previous image tag in the specific service values file:
   ```bash
   # Example: revert tag in customers-service.yaml
   git checkout HEAD~1 -- helm-values/customers-service.yaml
   git commit -m "hotfix: rollback customers-service to previous stable tag"
   git push origin main
   ```
3. **ArgoCD Sync:**
   - **Dev:** ArgoCD will automatically detect the Git push and sync within 3 minutes.
   - **Prod:** Go to the ArgoCD UI/CLI, select `customers-service-prod`, and click **Sync** (or execute via CLI):
     ```bash
     argocd app sync customers-service-prod
     ```

---

## Scenario 2: Emergency Rollback via ArgoCD UI/CLI

If you need an immediate rollback without waiting for a Git commit push:

### Steps:
1. Access the ArgoCD CLI or port-forward the UI:
   ```bash
   kubectl port-forward svc/argocd-server -n argocd 8443:443
   ```
2. Open `https://localhost:8443` and log in.
3. Select the affected application (e.g., `customers-service-prod`).
4. Click **History & Rollback**.
5. Select the last known good revision/deployment and click **Rollback**.

---

## Verify Rollback

Confirm that the pods are running the previous stable image tag and passing health checks:

```bash
# Check pod image
kubectl get deployment customers-service -n petclinic-prod -o jsonpath='{.spec.template.spec.containers[0].image}'

# Check pod status and readiness
kubectl get pods -n petclinic-prod -l app.kubernetes.io/name=customers-service
```
