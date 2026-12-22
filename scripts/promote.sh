#!/usr/bin/env bash
set -euo pipefail

TARGET_ENV="${1:-}"
VALID_ENVS=("dev" "qa" "perf" "uat" "pre-prod" "prod")

# 1. Validate environment argument
if [[ -z "$TARGET_ENV" ]]; then
  echo "❌ Error: No target environment specified."
  echo "Usage: $0 <dev|qa|perf|uat|pre-prod|prod>"
  exit 1
fi

if [[ ! -d "k8s/overlays/${TARGET_ENV}" ]]; then
  echo "❌ Error: Overlay directory 'k8s/overlays/${TARGET_ENV}' does not exist."
  echo "Valid environments: ${VALID_ENVS[*]}"
  exit 1
fi

# 2. Safety confirmation for production
if [[ "$TARGET_ENV" == "prod" ]]; then
  read -r -p "⚠️  You are about to promote to PRODUCTION (p01-prod). Continue? [y/N]: " confirm
  if [[ ! "$confirm" =~ ^[Yy]$ ]]; then
    echo "Promotion cancelled."
    exit 0
  fi
fi

# 3. Preview and apply Kustomize manifests
echo "🚀 Promoting P01 3-Tier stack to environment: ${TARGET_ENV} (namespace: p01-${TARGET_ENV})..."
kubectl apply -k "k8s/overlays/${TARGET_ENV}"

# 4. Wait for rollout completion
echo "⏳ Waiting for backend and frontend rollouts to complete..."
kubectl rollout status deployment/backend -n "p01-${TARGET_ENV}" --timeout=90s
kubectl rollout status deployment/frontend -n "p01-${TARGET_ENV}" --timeout=90s

# 5. Display current pod status
echo "✅ Promotion to ${TARGET_ENV} succeeded! Current resources:"
kubectl get pods,svc -n "p01-${TARGET_ENV}"
