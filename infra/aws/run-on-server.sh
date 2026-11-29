#!/bin/bash
# Runs a shell command on the SmartRecruit k3s server through AWS Systems Manager and prints its output.
# Used by the GitHub Actions pipelines; works from any machine with AWS credentials too.
set -euo pipefail
COMMAND=${1:?command to run}
REGION=${AWS_REGION:-eu-west-3}
INSTANCE=$(aws ec2 describe-instances --region "$REGION" \
  --filters Name=tag:Project,Values=smartrecruit Name=instance-state-name,Values=running \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)
[ "$INSTANCE" != "None" ] || { echo "SmartRecruit server not found or not running."; exit 1; }
PARAMS=$(jq -n --arg c "$COMMAND" '{commands: [$c], executionTimeout: ["1800"]}')
ID=$(aws ssm send-command --region "$REGION" --instance-ids "$INSTANCE" --document-name AWS-RunShellScript \
  --comment "SmartRecruit deploy" --parameters "$PARAMS" --query Command.CommandId --output text)
echo "Command $ID on $INSTANCE"
while true; do
  sleep 10
  STATUS=$(aws ssm get-command-invocation --region "$REGION" --command-id "$ID" --instance-id "$INSTANCE" --query Status --output text 2>/dev/null || echo Pending)
  case "$STATUS" in Pending|InProgress|Delayed) continue ;; esac
  aws ssm get-command-invocation --region "$REGION" --command-id "$ID" --instance-id "$INSTANCE" --query StandardOutputContent --output text
  aws ssm get-command-invocation --region "$REGION" --command-id "$ID" --instance-id "$INSTANCE" --query StandardErrorContent --output text >&2
  [ "$STATUS" = Success ] && exit 0
  echo "Deploy finished with status $STATUS"; exit 1
done
