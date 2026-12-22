#!/usr/bin/env bash
set -euo pipefail
echo "=== Validating Local Docker Compose ==="
curl -sf http://localhost:5002/health && echo ""
curl -sf http://localhost:8085/health && echo ""
curl -sf http://localhost:8085/api/tasks | head -c 200 && echo ""
echo "=== Validating KinD Dev Namespace ==="
kubectl get pods -n p01-dev || true
