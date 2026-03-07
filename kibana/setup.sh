#!/bin/bash
set -euo pipefail

KIBANA="${KIBANA_URL:-http://localhost:5601}"
ES="${ES_URL:-http://localhost:9200}"
DIR="$(cd "$(dirname "$0")" && pwd)"

kpost() {
  curl -sf -X POST "$KIBANA/$1" \
    -H "kbn-xsrf: true" \
    -H "Content-Type: application/json" \
    --data-binary "@$2"
}

echo "Creating Elasticsearch index template..."
curl -sf -X PUT "$ES/_index_template/flowcap" \
  -H "Content-Type: application/json" \
  --data-binary "@$DIR/../elasticsearch/index-template.json"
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
  -d '{"data_view":{"fieldFormats":{"bytes":{"id":"bytes","params":{}},"duration_ns":{"id":"duration","params":{"inputFormat":"nanoseconds","outputFormat":"humanizePrecise"}},"duration_sec":{"id":"duration","params":{"inputFormat":"seconds","outputFormat":"humanizePrecise"}},"src_port":{"id":"number","params":{"pattern":"0"}},"dst_port":{"id":"number","params":{"pattern":"0"}}},"runtimeFieldMap":{"tcp_flags_readable":{"type":"keyword","script":{"source":"if (doc[\"tcp_flags\"].size() == 0) { return; } String hex = doc[\"tcp_flags\"].value; if (hex == null || hex.length() < 2) { return; } String hexNum = hex.startsWith(\"0x\") ? hex.substring(2) : hex; if (hexNum.isEmpty()) { return; } int flags = 0; try { flags = Integer.parseInt(hexNum, 16); } catch (Exception e) { return; } if (flags == 0) { emit(\"NONE (\" + hex + \")\"); return; } List names = new ArrayList(); if ((flags & 0x01) != 0) names.add(\"FIN\"); if ((flags & 0x02) != 0) names.add(\"SYN\"); if ((flags & 0x04) != 0) names.add(\"RST\"); if ((flags & 0x08) != 0) names.add(\"PSH\"); if ((flags & 0x10) != 0) names.add(\"ACK\"); if ((flags & 0x20) != 0) names.add(\"URG\"); emit(String.join(\",\", names) + \" (\" + hex + \")\");"}}}}}'
echo ""

for f in "$DIR"/objects/viz-*.json; do
  name=$(basename "$f" .json)
  echo "Creating $name..."
  kpost "api/saved_objects/visualization/flowcap-${name#viz-}?overwrite=true" "$f"
done

echo "Creating dashboard..."
kpost "api/saved_objects/dashboard/flowcap-dashboard?overwrite=true" "$DIR/objects/dashboard.json"

echo ""
echo "Done. Open $KIBANA → Analytics → Dashboards → Flowcap Network Flows"
