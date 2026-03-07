# flowcap-lab

[![Docker](https://img.shields.io/badge/Docker-required-2496ED?logo=docker&logoColor=white)](https://www.docker.com/)
[![Elasticsearch](https://img.shields.io/badge/Elasticsearch-8.19.12-005571?logo=elasticsearch&logoColor=white)](https://www.elastic.co/)
[![Kibana](https://img.shields.io/badge/Kibana-8.19.12-005571?logo=kibana&logoColor=white)](https://www.elastic.co/kibana)
[![Vector](https://img.shields.io/badge/Vector-0.53.0-FF6600?logo=datadog&logoColor=white)](https://vector.dev/)

Local testing environment for [flowcap](https://github.com/luk-kop/flowcap) using Vector, Elasticsearch, and Kibana.

## Stack

- **Elasticsearch 8.19.12** — flow log storage and indexing
- **Kibana 8.19.12** — visualization and dashboards
- **Vector 0.53.0** — log pipeline from flowcap to Elasticsearch

## Requirements

- Docker + Docker Compose
- [flowcap](https://github.com/luk-kop/flowcap) built locally

## Usage

Start the stack:

```bash
docker compose up -d
```

Wait for Kibana to be ready at <http://localhost:5601>, then pipe flowcap output into Vector:

```bash
sudo flowcap --format json --interface eth0 | docker compose exec -T vector vector --config /etc/vector/vector.toml
```

## Verify data in Elasticsearch

Before setting up Kibana, confirm that data has been indexed:

```bash
curl http://localhost:9200/_cat/indices?v
```

You should see an index named `flowcap-YYYY.MM.DD`.

To check Vector logs:

```bash
docker compose logs vector
```

## Kibana setup

Once data is in Elasticsearch, import the dashboards:

```bash
./kibana/setup.sh
```

Then open <http://localhost:5601> → **Analytics → Dashboards**.

This project provides three dashboards:

### 1. Flowcap Network Flows (Main Overview)

Comprehensive dashboard with 22 visualizations covering all aspects of network flow analysis.

**Basic traffic analysis:**

- Top 10 Source IPs by bytes and flows
- Top 10 Destination IPs by bytes and flows
- Traffic over time (bytes and packets)
- Protocol distribution — note: `protocol` field is a number (6=TCP, 17=UDP, 1=ICMP)
- Top destination ports and source ports

**Security analysis:**

- Port scan detection (unique ports per source IP)
- Short sessions (potential reconnaissance)
- Unusual ports traffic (non-standard ports)
- RST flag analysis (connection resets and failures)

**Performance & traffic analysis:**

- Top communication pairs (src→dst)
- Average flow size by protocol
- Packet size distribution
- Flow duration distribution
- TCP vs UDP traffic over time
- TCP flags analysis
- Long-lived connections (persistent sessions)

### 2. Flowcap - Security Deep Dive

Focused on security threats and anomalies:
- Port scan detection
- Short sessions (reconnaissance)
- Unusual ports traffic
- RST flag analysis (table and timeline)

### 3. Flowcap - Connection Analysis

Deep dive into connection patterns:
- Aggregated active time (by 5-tuple) - shows total active traffic time
- True session duration (by 5-tuple) - shows actual session duration including idle time
- Long flow records (single export cycle)
- Long-lived connections timeline
- Flow duration distribution
- Packet size distribution
- Average flow size by protocol
- Top communication pairs
- TCP flags analysis

**TCP Flags note:** TCP flags in flow records represent a bitwise OR of all flags seen during the entire flow lifetime, not individual packets. Common combinations:

- `ACK (0x10)` — data acknowledgment only
- `PSH,ACK (0x18)` — push data with acknowledgment
- `SYN,ACK (0x12)` — connection establishment response
- `FIN,ACK (0x11)` — connection termination only
- `FIN,SYN,PSH,ACK (0x1b)` — complete flow lifecycle (SYN to establish, PSH for data, FIN to close)

The last combination is normal for complete TCP sessions captured in a single flow record. Flowcap aggregates all TCP flags observed across multiple packets into one value.

This behavior is standard and compliant with NetFlow/IPFIX specifications. Flow exporters aggregate packets belonging to the same connection (5-tuple) to reduce data volume, combining TCP flags using bitwise OR. For detailed per-packet TCP flag analysis, use packet capture tools like tcpdump or Wireshark.

## Technical Details

**Index Management:**
- **Index template**: Automatically applied to `flowcap-*` indices with optimized mappings
- **Index pattern**: `flowcap-YYYY.MM.DD` (daily indices)

**Data Enrichment:**
- **Runtime fields**:
  - `protocol_name` - Converts protocol numbers to names (e.g., 6 → TCP (6))
  - `tcp_flags_readable` - Decodes TCP flags to human-readable format (e.g., 0x18 → PSH,ACK (0x18))
- **Field formats**:
  - `bytes` - Formatted as human-readable sizes (KB, MB, GB)
  - `duration_ns` / `duration_sec` - Formatted as human-readable durations
  - `src_port` / `dst_port` - Formatted as integers without decimals

**Visualizations:**
- **Total**: 23 visualizations across 3 dashboards
- **Main dashboard**: 22 visualizations (overview, security, performance)
- **Security dashboard**: 5 visualizations (focused on threats)
- **Connection dashboard**: 9 visualizations (session analysis)

## Teardown

```bash
docker compose down -v
```

The `-v` flag removes the Elasticsearch data volume.
