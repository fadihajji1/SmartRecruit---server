#!/bin/sh
# Runs once after each install/upgrade (Helm hook): log retention, index mappings, Kibana index patterns and dashboard.
set -eu
ES=http://elasticsearch:9200
KB=http://kibana:5601

echo "waiting for Elasticsearch"
until curl -fsS -o /dev/null "$ES/_cluster/health"; do sleep 5; done

echo "retention: ${RETENTION_DAYS} days"
curl -fsS -X PUT "$ES/_ilm/policy/smartrecruit-logs" -H 'Content-Type: application/json' \
  -d "{\"policy\":{\"phases\":{\"hot\":{\"actions\":{}},\"delete\":{\"min_age\":\"${RETENTION_DAYS}d\",\"actions\":{\"delete\":{}}}}}}"
echo
for kind in access app other; do
  curl -fsS -X PUT "$ES/_index_template/smartrecruit-$kind" -H 'Content-Type: application/json' --data-binary "@/setup/template-$kind.json"
  echo
done

echo "waiting for Kibana"
until curl -fsS -o /dev/null "$KB/api/status"; do sleep 10; done

RESULT=$(curl -fsS -X POST "$KB/api/saved_objects/_import?overwrite=true" -H 'kbn-xsrf: true' --form file=@/setup/kibana-objects.ndjson)
echo "$RESULT"
echo "$RESULT" | grep -q '"success":true' || { echo "Kibana import failed"; exit 1; }
curl -fsS -X POST "$KB/api/kibana/settings" -H 'kbn-xsrf: true' -H 'Content-Type: application/json' \
  -d '{"changes":{"defaultIndex":"smartrecruit-app"}}'
echo
echo "logging setup done"
