#!/usr/bin/env bash
set -euo pipefail
docker build -t srinutechguru/p01-frontend:v1.0.0 ./app/frontend
docker build -t srinutechguru/p01-backend:v1.0.0 ./app/backend
kind load docker-image srinutechguru/p01-frontend:v1.0.0 --name cka || true
kind load docker-image srinutechguru/p01-backend:v1.0.0 --name cka || true
echo "Images built and loaded into KinD cluster."
