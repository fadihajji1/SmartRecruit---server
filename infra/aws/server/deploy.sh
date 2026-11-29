#!/bin/bash
# Deploys SmartRecruit with Helm on the k3s server (started by smartrecruit-sync, or by hand as root):
#   deploy.sh backend  <tag>[@<id>]   charts from s3://<bucket>/bundles/<tag>.tgz + backend images <tag>
#   deploy.sh frontend <tag>[@<id>]   web app image <tag>, charts unchanged
# <id> distinguishes two publications of the same tag (pipeline re-runs). The result is written to
# s3://<bucket>/status/<component>-<tag>-<id>.json, which pipelines and scripts/release.ps1 wait for.
# helm --atomic rolls a failed upgrade back automatically: the previous version keeps running.
set -euo pipefail
export KUBECONFIG=/etc/rancher/k3s/k3s.yaml
WHAT=${1:?backend or frontend}
FULL=${2:?image tag}
TAG=${FULL%%@*}
ID=${FULL#*@}
STATE=/opt/smartrecruit
REGION=$(cat $STATE/region)
HOST=$(cat $STATE/host)
BUCKET=$(cat $STATE/bucket)
REGISTRY=$(cat $STATE/registry)
STATUS_KEY="status/$WHAT-$TAG-$ID.json"

report() { # report <success|failed> <message>
  local revision
  revision=$(helm -n smartrecruit history smartrecruit --max 1 -o json 2>/dev/null | jq -r '.[0].revision // empty' || true)
  jq -n --arg c "$WHAT" --arg t "$TAG" --arg id "$ID" --arg r "$1" --arg m "$2" --arg rev "$revision" --arg at "$(date -u +%FT%TZ)" \
    '{component: $c, tag: $t, id: $id, result: $r, message: $m, helmRevision: $rev, finishedAt: $at}' \
    | aws s3 cp - "s3://$BUCKET/$STATUS_KEY" --region "$REGION" --quiet || true
  echo "[$1] $2"
}
trap 'report failed "deploy.sh stopped at line $LINENO (see journalctl -u smartrecruit-sync)"' ERR

touch $STATE/tags
# shellcheck disable=SC1091
source $STATE/tags
if [ "$WHAT" = backend ]; then
  aws s3 cp "s3://$BUCKET/bundles/$TAG.tgz" /tmp/bundle.tgz --region "$REGION" --quiet
  rm -rf $STATE/bundle.new
  mkdir -p $STATE/bundle.new
  tar xzf /tmp/bundle.tgz -C $STATE/bundle.new
  rm -rf $STATE/bundle
  mv $STATE/bundle.new $STATE/bundle
  BACKEND_TAG=$TAG
else
  FRONTEND_TAG=$TAG
fi
if [ -z "${BACKEND_TAG:-}" ] || [ ! -d $STATE/bundle/charts/smartrecruit ]; then
  report failed "no backend release deployed yet: publish the backend first"
  exit 1
fi
FRONTEND_TAG=${FRONTEND_TAG:-latest}

# namespaces are created by Terraform (infra/terraform/envs/lab-k8s)
kubectl get namespace smartrecruit >/dev/null
kubectl get namespace logging >/dev/null
/usr/local/bin/ecr-refresh
/usr/local/bin/smartrecruit-secrets

CHARTS=$STATE/bundle/charts
if [ -d $CHARTS/smartrecruit-logging ]; then
  helm upgrade --install smartrecruit-logging $CHARTS/smartrecruit-logging --namespace logging \
    -f $CHARTS/smartrecruit-logging/values-aws.yaml -f $STATE/secrets/logging.json \
    --set global.host="$HOST" \
    --atomic --timeout 20m --history-max 10
fi

helm upgrade --install smartrecruit $CHARTS/smartrecruit --namespace smartrecruit \
  -f $CHARTS/smartrecruit/values-aws.yaml -f $STATE/secrets/app.json \
  --set global.host="$HOST" \
  --set global.imageRegistry="$REGISTRY" \
  --set global.imageTag="$BACKEND_TAG" \
  --set frontend.image.tag="$FRONTEND_TAG" \
  --set backup.s3Bucket="$BUCKET" \
  --set backup.region="$REGION" \
  --atomic --timeout 20m --history-max 10

printf 'BACKEND_TAG=%s\nFRONTEND_TAG=%s\n' "$BACKEND_TAG" "$FRONTEND_TAG" > $STATE/tags
report success "deployed backend=$BACKEND_TAG frontend=$FRONTEND_TAG on https://$HOST"
