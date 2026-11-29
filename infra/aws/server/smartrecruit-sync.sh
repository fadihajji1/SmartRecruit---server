#!/bin/bash
# Run every 2 minutes by smartrecruit-sync.timer: deploys a release published in S3 (pull-based delivery, so
# GitHub and the workstation never need to reach the server). A publication is tried once; publish again to retry.
set -euo pipefail
exec 9>/run/smartrecruit-sync.lock
flock -n 9 || exit 0
STATE=/opt/smartrecruit
REGION=$(cat $STATE/region)
BUCKET=$(cat $STATE/bucket)
[ -f $STATE/bootstrap-done ] || exit 0
wanted() { aws s3 cp "s3://$BUCKET/release/$1" - --region "$REGION" 2>/dev/null | tr -d '[:space:]' || true; }
for component in backend frontend; do
  FULL=$(wanted $component)
  [ -n "$FULL" ] || continue
  [ "$FULL" != "$(cat $STATE/last-attempt-$component 2>/dev/null || true)" ] || continue
  # the web app needs the charts from a backend release
  if [ "$component" = frontend ] && ! grep -q '^BACKEND_TAG=.' $STATE/tags 2>/dev/null; then continue; fi
  echo "$FULL" > $STATE/last-attempt-$component
  aws s3 cp "s3://$BUCKET/deploy.sh" $STATE/deploy.sh --region "$REGION" --quiet
  sed -i 's/\r$//' $STATE/deploy.sh
  bash $STATE/deploy.sh $component "$FULL" || echo "deployment of $component $FULL failed; see the status file in S3"
done
