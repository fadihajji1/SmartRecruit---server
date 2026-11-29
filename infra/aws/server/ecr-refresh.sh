#!/bin/bash
# Keeps the "ecr-pull" image pull secret valid (an ECR token lasts 12 hours; the timer runs every 6).
set -euo pipefail
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
STATE=/opt/smartrecruit
REGION=$(cat $STATE/region)
REGISTRY=$(cat $STATE/registry)
if ! kubectl get namespace smartrecruit >/dev/null 2>&1; then
  echo "namespace smartrecruit does not exist yet (terraform envs/lab-k8s creates it)"
  exit 0
fi
kubectl -n smartrecruit create secret docker-registry ecr-pull \
  --docker-server="$REGISTRY" --docker-username=AWS \
  --docker-password="$(aws ecr get-login-password --region "$REGION")" \
  --dry-run=client -o yaml | kubectl apply -f -
