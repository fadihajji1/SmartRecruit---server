#!/bin/bash
# Used by the pipelines: waits until the server reports the result of a publication.
#   wait-release.sh <backend|frontend> <tag> <id>
# Exit 0 on success, 1 on failure. If the server is stopped (Learner Lab session ended) it exits 0 with a warning:
# the release stays published and is deployed when the server starts again.
set -euo pipefail
WHAT=$1; TAG=$2; ID=$3
REGION=${AWS_REGION:-us-east-1}
BUCKET="smartrecruit-deploy-$(aws sts get-caller-identity --query Account --output text)"
STATE=$(aws ec2 describe-instances --region "$REGION" \
  --filters Name=tag:Project,Values=smartrecruit Name=tag:Role,Values=k3s-server \
  --query 'Reservations[].Instances[].State.Name' --output text)
if [ "$STATE" != "running" ]; then
  echo "::warning::SmartRecruit server is '$STATE' (Learner Lab session ended?). The release is published and will be deployed when the server starts."
  exit 0
fi
KEY="status/$WHAT-$TAG-$ID.json"
for i in $(seq 1 90); do
  if aws s3 cp "s3://$BUCKET/$KEY" /tmp/status.json --region "$REGION" --quiet 2>/dev/null; then
    cat /tmp/status.json
    [ "$(jq -r .result /tmp/status.json)" = success ] && exit 0
    echo "::error::Deployment failed; Helm rolled back to the previous version."
    exit 1
  fi
  sleep 20
done
echo "::error::No result after 30 minutes. Check the server: journalctl -u smartrecruit-sync"
exit 1
