#!/bin/bash
# Reads the secrets from SSM Parameter Store (created by Terraform) and writes the Helm values files
# /opt/smartrecruit/secrets/app.json and logging.json (root only). Nothing is printed.
set -euo pipefail
STATE=/opt/smartrecruit
REGION=$(cat $STATE/region)
PREFIX=$(cat $STATE/ssm-prefix)
mkdir -p $STATE/secrets
chmod 700 $STATE/secrets
umask 077
PARAMS=$(aws ssm get-parameters-by-path --path "$PREFIX" --with-decryption --region "$REGION" --output json)
get() {
  local value
  value=$(echo "$PARAMS" | jq -r --arg n "$PREFIX/$1" '.Parameters[] | select(.Name == $n) | .Value')
  if [ -z "$value" ]; then echo "missing SSM parameter $PREFIX/$1" >&2; exit 1; fi
  printf '%s' "$value"
}
jq -n \
  --arg jwt "$(get jwt-secret)" \
  --arg pg "$(get postgres-password)" \
  --arg admin "$(get admin-password)" \
  --arg mu "$(get minio-root-user)" \
  --arg mp "$(get minio-root-password)" \
  --arg ml "$(get cv-ml-api-key)" \
  '{secrets: {jwtSecret: $jwt, postgresPassword: $pg, adminPassword: $admin, minioRootUser: $mu, minioRootPassword: $mp, cvMlApiKey: $ml}}' \
  > $STATE/secrets/app.json
HTPASSWD="admin:$(openssl passwd -apr1 "$(get kibana-password)")"
jq -n --arg h "$HTPASSWD" '{kibana: {htpasswd: $h}}' > $STATE/secrets/logging.json
# refuse to continue with an empty secret (a missing parameter inside $(...) does not stop the script by itself)
jq -e '[.secrets[] | select(. == "")] | length == 0' $STATE/secrets/app.json >/dev/null \
  || { echo "an SSM secret is empty under $PREFIX" >&2; exit 1; }
