# p01-3tier-nodejs-mysql-nginx — SrinuTechGuru DevSecOps & GitOps Project

## 1. Purpose of This Project

`p01-3tier-nodejs-mysql-nginx` is a production-style, 3-tier web application and end-to-end **CI/CD + GitOps** capstone built for the **SrinuTechGuru** DevOps & Kubernetes lab. It demonstrates how a real engineering team builds, secures, deploys, promotes, and rolls back an application across **6 isolated Kubernetes environments** (`dev`, `qa`, `perf`, `uat`, `pre-prod`, `prod`) using:

- **Application Stack:** Nginx frontend, Node.js 20 Express backend API, and MySQL 8.0 database.
- **CI/CD (Jenkins):** Two pipeline modes — `Jenkinsfile` (direct `kubectl apply` with 6 RBAC manager approval gates) and `Jenkinsfile.gitops` (builds immutable Docker images, scans, updates `newTag` in `k8s/overlays/dev/kustomization.yaml`, and pushes back to `main`).
- **GitOps (ArgoCD + Kustomize):** Single `ApplicationSet` (`p01-3tier-envs`) managing all 6 overlays with `ApplyOutOfSyncOnly=true`, `ServerSideApply=true`, `CreateNamespace=true`, `prune: true`, and `selfHeal: true`, triggered instantly via GitHub Webhooks through `ngrok`.
- **High Availability & Scaling:** Includes `PodDisruptionBudget` (`pre-prod`, `prod`) and `HorizontalPodAutoscaler` (`prod`).


## 2. Folder Structure

p01-3tier-nodejs-mysql-nginx/
├── additional_info.txt
├── app/
│   ├── backend/
│   │   ├── Dockerfile
│   │   ├── package.json
│   │   └── server.js
│   └── frontend/
│       ├── Dockerfile
│       ├── index.html
│       └── nginx.conf
├── Architecture.png
├── argocd/
│   └── applicationset.yaml
├── database/
│   └── init.sql
├── docker-compose.yml
├── env-example
├── Execution-validation-steps.txt
├── gitignore-example
├── Jenkinsfile
├── Jenkinsfile.gitops
├── k8s/
│   ├── base/
│   │   ├── backend.yaml
│   │   ├── frontend.yaml
│   │   ├── kustomization.yaml
│   │   ├── mysql-init-configmap.yaml
│   │   └── mysql.yaml
│   └── overlays/
│       ├── dev/
│       │   └── kustomization.yaml
│       ├── perf/
│       │   └── kustomization.yaml
│       ├── pre-prod/
│       │   ├── kustomization.yaml
│       │   └── pdb.yaml
│       ├── prod/
│       │   ├── hpa.yaml
│       │   ├── kustomization.yaml
│       │   └── pdb.yaml
│       ├── qa/
│       │   └── kustomization.yaml
│       └── uat/
│           └── kustomization.yaml
├── project_architecture
└── scripts/
    ├── build-and-load.sh
    ├── promote-sh-steps.txt
    ├── promote.sh
    └── validate.sh


--------------------------

3. Execution Steps:

Step 1: Build & Load Local Images into KinD

Bash
./scripts/build-and-load.sh

Sample Output:
Image: "srinutechguru/p01-frontend:v1.0.0" ... loading...
Image: "srinutechguru/p01-backend:v1.0.0" ... loading...
Images built and loaded into KinD cluster.

Step 2: Deploy All 6 Environments via ArgoCD ApplicationSet

Bash
kubectl apply -f argocd/applicationset.yaml

Sample Output:
applicationset.argoproj.io/p01-3tier-envs configured

Step 3: Enable Server-Side Diff in ArgoCD (Prevents Phantom OutOfSync)

Bash
kubectl patch configmap argocd-cmd-params-cm -n argocd \
  --type merge \
  -p '{"data":{"controller.diff.server.side":"true"}}'
kubectl rollout restart statefulset/argocd-application-controller -n argocd

Sample Output:
configmap/argocd-cmd-params-cm patched
statefulset.apps/argocd-application-controller restarted
Step 4: Start ngrok Tunnel for GitHub Webhook


Bash
ngrok http [https://192.168.97.202](https://192.168.97.202)
Use the forwarding URL + /api/webhook in GitHub (Settings → Webhooks):

https://<your-ngrok-domain>/api/webhook
- Content type: application/json
- Secret: Same value as webhook.github.secret in argocd-secret
- Events: Just the push event

Step 5: Promote a Verified Tag from dev → qa → prod (GitOps)

Bash
DEV_TAG=$(grep -m1 'newTag:' k8s/overlays/dev/kustomization.yaml | awk '{print $2}')
TARGET_ENV="qa"

git checkout -b promote/${TARGET_ENV}-${DEV_TAG}
sed -i '' "s/newTag:.*/newTag: ${DEV_TAG}/g" k8s/overlays/${TARGET_ENV}/kustomization.yaml
git add k8s/overlays/${TARGET_ENV}/kustomization.yaml
git commit -m "chore(promote): promote ${DEV_TAG} to ${TARGET_ENV}"
git push -u origin promote/${TARGET_ENV}-${DEV_TAG}

Open a GitHub Pull Request and merge into main. ArgoCD automatically syncs p01-3tier-qa via webhook.

Step 6: Instant GitOps Rollback
Do not run kubectl rollout undo when selfHeal: true is enabled. Revert the commit in Git:

Bash
git revert HEAD --no-edit
git push origin main

4. Validation Steps:
1. Check All 6 ArgoCD Applications

Bash
kubectl get applications -n argocd

Expected Output:

Plaintext
NAME                 SYNC STATUS   HEALTH STATUS
p01-3tier-dev        Synced        Healthy
p01-3tier-perf       Synced        Healthy
p01-3tier-pre-prod   Synced        Healthy
p01-3tier-prod       Synced        Healthy
p01-3tier-qa         Synced        Healthy
p01-3tier-uat        Synced        Healthy
2. Verify All Pods Across All 6 Namespaces

Bash
kubectl get pods -A | grep p01-
Expected: All frontend, backend, and mysql pods show 1/1 Running.

3. Verify syncOptions Propagated to All 6 Apps

Bash
kubectl get applications -n argocd \
  -o jsonpath='{range .items[*]}{.metadata.name}: {.spec.syncPolicy.syncOptions}{"\n"}{end}' | grep p01-3tier
Expected: ["CreateNamespace=true","ApplyOutOfSyncOnly=true","ServerSideApply=true"].

4. Verify Image Tags Match Across Environments

Bash
for env in dev qa perf uat pre-prod prod; do
  echo "=== p01-${env} ==="
  kubectl get deploy -n p01-${env} -o custom-columns=NAME:.metadata.name,IMAGE:.spec.template.spec.containers[0].image --no-headers
done

5. Verify Live Webhook Delivery
Check ngrok web UI: http://127.0.0.1:4040 (POST /api/webhook → 200 OK).

Check ArgoCD server logs:

Bash
kubectl logs -n argocd -l app.kubernetes.io/name=argocd-server --tail=30 | grep -i webhook

6. Check for Real Manifest Drift (kubectl diff)

Bash
kubectl diff -k k8s/overlays/dev -n p01-dev
Empty output (exit code 0) means the live cluster matches Git exactly.



Important Points to Remember (Production & Interview Tips):
Secrets Management (Never Hardcode in Git): Dummy passwords (rootpass123, stgpass123) are inline in k8s/base/mysql.yaml purely for local lab convenience. In production, use valueFrom.secretKeyRef backed by External Secrets Operator (ESO) (AWS Secrets Manager / HashiCorp Vault / Azure Key Vault) or Bitnami Sealed Secrets—do not commit plaintext passwords or Base64 secret.yaml files to Git.

Build Once, Promote Many: In GitOps, only CI (Jenkinsfile.gitops) builds the Docker image for dev. Promotion to qa, perf, uat, pre-prod, and prod reuses the exact same immutable tag.

ArgoCD Speed Optimization: Combine ApplyOutOfSyncOnly=true, ServerSideApply=true, and controller.diff.server.side: "true" when managing monorepo Kustomize overlays.

Rollback via Git: With selfHeal: true, manual kubectl changes get reverted automatically. Use git revert and push to main for instant, audited rollbacks.

Local KinD Lab Hygiene: Include explicit requests and limits on databases (mysql) so they get Burstable QoS instead of BestEffort.
