#!/usr/bin/env bash
# Lab 2-style diagnostic for the SmartRecruit cluster (run on the server: sudo -i; bash check-cluster.sh)
set -e
export KUBECONFIG=${KUBECONFIG:-/etc/rancher/k3s/k3s.yaml}
echo "1. Nodes :";        kubectl get nodes -o wide
echo "2. Namespaces :";   kubectl get ns smartrecruit logging
echo "3. Pods :";         kubectl -n smartrecruit get pods; kubectl -n logging get pods
echo "4. Services :";     kubectl -n smartrecruit get svc
echo "5. Ingress :";      kubectl get ingress -A
echo "6. Certificates :"; kubectl get certificate -A || true
echo "7. Helm :";         helm list -A
HOST=$(kubectl -n smartrecruit get ingress smartrecruit -o jsonpath='{.spec.rules[0].host}')
echo "8. DNS :";          getent hosts "$HOST" || echo "-> $HOST does not resolve"
echo "9. HTTPS :";        curl -s -o /dev/null -w "%{http_code}\n" "https://$HOST/" || true
