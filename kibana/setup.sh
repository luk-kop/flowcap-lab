#!/bin/bash
set -euo pipefail

KIBANA="${KIBANA_URL:-http://localhost:5601}"
ES="${ES_URL:-http://localhost:9200}"
DIR="$(cd "$(dirname "$0")" && pwd)"

kpost() {
  curl -sf -X POST "$KIBANA/$1" \
    -H "kbn-xsrf: true" \
    -H "Content-Type: application/json" \
    --data-binary "@$2" -o /dev/null
}

echo "Creating Elasticsearch index template..."
if ! curl -sf -X PUT "$ES/_index_template/flowcap" \
  -H "Content-Type: application/json" \
  --data-binary "@$DIR/../elasticsearch/index-template.json" -o /dev/null; then
  echo "Error: Failed to create index template"
  exit 1
fi
echo ""

echo "Waiting for Kibana..."
until curl -sf "$KIBANA/api/status" | grep -q '"level":"available"'; do
  sleep 2
done
echo "Kibana is ready."

echo "Creating data view..."
kpost "api/data_views/data_view" "$DIR/objects/data-view.json"
echo ""

echo "Setting field formats..."
curl -sf -X POST "$KIBANA/api/data_views/data_view/flowcap" \
  -H "kbn-xsrf: true" \
  -H "Content-Type: application/json" \
  --data-binary "@$DIR/objects/field-formats.json" -o /dev/null
echo ""

for f in "$DIR"/objects/viz-*.json; do
  name=$(basename "$f" .json)
  echo "Creating $name..."
  kpost "api/saved_objects/visualization/flowcap-${name#viz-}?overwrite=true" "$f"
done

echo "Creating main dashboard..."
kpost "api/saved_objects/dashboard/flowcap-dashboard?overwrite=true" "$DIR/objects/dashboard.json"

echo "Creating security dashboard..."
kpost "api/saved_objects/dashboard/flowcap-security?overwrite=true" "$DIR/objects/dashboard-security.json"

echo "Creating connections dashboard..."
kpost "api/saved_objects/dashboard/flowcap-connections?overwrite=true" "$DIR/objects/dashboard-connections.json"

echo ""
echo "Done. Open $KIBANA → Analytics → Dashboards"
echo "Available dashboards:"
echo "  - Flowcap Network Flows (main overview)"
echo "  - Flowcap - Security Deep Dive"
echo "  - Flowcap - Connection Analysis"
