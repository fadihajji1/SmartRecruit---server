#!/bin/bash
# Runs on the k3s server (started by smartrecruit-sync when a new release appears in S3, or by hand):
#   deploy.sh backend <tag>    new manifests (from S3) + new backend images
#   deploy.sh frontend <tag>   new web app image, manifests unchanged
# Remembers the last backend and frontend tags so each pipeline only moves its own images.
set -euo pipefail
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
WHAT=${1:?backend or frontend}; TAG=${2:?image tag}
STATE=/opt/smartrecruit
REGION=$(cat $STATE/region)
OVERLAY=$(cat $STATE/overlay 2>/dev/null || echo aws)   # aws, or aws-lab on a Learner Lab server
# host name from the current public address (an Elastic IP keeps it stable): 1.2.3.4 -> 1-2-3-4.sslip.io
MD_TOKEN=$(curl -sX PUT http://169.254.169.254/latest/api/token -H 'X-aws-ec2-metadata-token-ttl-seconds: 60')
HOST="$(curl -s -H "X-aws-ec2-metadata-token: $MD_TOKEN" http://169.254.169.254/latest/meta-data/public-ipv4 | tr . -).sslip.io"
ACCOUNT=$(aws sts get-caller-identity --query Account --output text)
REGISTRY="$ACCOUNT.dkr.ecr.$REGION.amazonaws.com"
BUCKET="smartrecruit-deploy-$ACCOUNT"
touch $STATE/tags; source $STATE/tags

if [ "$WHAT" = backend ]; then
  aws s3 cp "s3://$BUCKET/bundles/$TAG.tgz" /tmp/bundle.tgz --region "$REGION"
  rm -rf $STATE/bundle.new && mkdir -p $STATE/bundle.new && tar xzf /tmp/bundle.tgz -C $STATE/bundle.new
  rm -rf $STATE/bundle && mv $STATE/bundle.new $STATE/bundle
  BACKEND_TAG=$TAG
else
  FRONTEND_TAG=$TAG
fi
BACKEND_TAG=${BACKEND_TAG:-latest}; FRONTEND_TAG=${FRONTEND_TAG:-latest}
printf 'BACKEND_TAG=%s\nFRONTEND_TAG=%s\n' "$BACKEND_TAG" "$FRONTEND_TAG" > $STATE/tags
[ -d $STATE/bundle/kubernetes ] || { echo "No backend release yet: run the backend pipeline first."; exit 1; }

/usr/local/bin/ecr-refresh
mkdir -p $STATE/release
{
  echo "apiVersion: kustomize.config.k8s.io/v1beta1"
  echo "kind: Kustomization"
  echo "resources:"
  echo "  - ../bundle/kubernetes/overlays/$OVERLAY"
  echo "images:"
  for s in identity-service recruitment-service candidate-ai-service subscription-service interview-service notification-service analytics-service api-gateway; do
    printf '  - name: smartrecruit/%s\n    newName: %s/smartrecruit/%s\n    newTag: "%s"\n' "$s" "$REGISTRY" "$s" "$BACKEND_TAG"
  done
  printf '  - name: smartrecruit/frontend\n    newName: %s/smartrecruit/frontend\n    newTag: "%s"\n' "$REGISTRY" "$FRONTEND_TAG"
  cat <<YAML
patches:
  - target:
      kind: Ingress
      name: smartrecruit
    patch: |-
      - op: replace
        path: /spec/rules/0/host
        value: $HOST
      - op: replace
        path: /spec/tls/0/hosts/0
        value: $HOST
  - patch: |-
      apiVersion: v1
      kind: ConfigMap
      metadata:
        name: smartrecruit-config
        namespace: smartrecruit
      data:
        CORS_ALLOWED_ORIGINS: https://$HOST
        INTERVIEW_ROOM_ALLOWED_ORIGINS: https://$HOST
YAML
} > $STATE/release/kustomization.yaml

kubectl apply -k $STATE/release
for d in $(kubectl -n smartrecruit get deploy -o name); do
  kubectl -n smartrecruit rollout status "$d" --timeout=900s
done
kubectl -n smartrecruit get pods
echo "Deployed backend=$BACKEND_TAG frontend=$FRONTEND_TAG on https://$HOST"
