# Traffic Anomaly Detection Module

Intelligent network traffic analysis and anomaly detection for SOAR security operations.

## Features

- **Baseline Collection**: Captures and analyzes normal network traffic patterns
- **Anomaly Detection**: Identifies port scans, unusual protocols, suspicious traffic
- **Real-time Alerts**: Sends security findings to SOAR webhook for automated response
- **Dashboard Integration**: CloudWatch metrics for monitoring infrastructure
- **Comprehensive Reporting**: JSON reports with severity levels and recommendations

## Components

### 1. collect_baseline.sh
Collects network traffic baselines over specified time periods.

```bash
./collect_baseline.sh eth0 ./baselines 86400
# Captures 24 hours of traffic on eth0, saves to ./baselines
```

**Captures**:
- Network protocol distribution
- Port usage patterns
- Source/destination IPs
- Packet sizes and frequencies
- Baseline statistics in JSON format

### 2. anomaly_detector.py
Analyzes PCAP files and detects network anomalies.

```bash
python3 anomaly_detector.py traffic.pcap \
  --baseline baseline_stats.json \
  --output report.json \
  --webhook http://soar-server:8000/webhook
```

**Detections**:
- **Port Scans**: Multiple ports from same source IP
- **Abnormal Ports**: Traffic on unusual port numbers
- **Protocol Anomalies**: Excessive ICMP, DNS tunneling, etc.
- **Bandwidth Anomalies**: Traffic volume deviations
- **Behavioral Anomalies**: Unusual timing or patterns

**Anomaly Scoring**:
- Score 0-30: Normal activity
- Score 30-60: Suspicious, warrants investigation
- Score 60+: High risk, escalate to SOAR

### 3. soar_integration.py (example)
Example integration with SOAR system.

```python
from anomaly_detector import TrafficAnalyzer

analyzer = TrafficAnalyzer(baseline_file='baseline.json')
report = analyzer.analyze_pcap('network_traffic.pcap')
analyzer.send_to_soar(report, webhook_url='http://soar:8000/webhook')
```

## Setup

### Prerequisites
```bash
sudo apt-get install tcpdump wireshark-common jq
pip install -r requirements.txt
```

### CloudWatch Integration
All anomalies are logged to CloudWatch for dashboard visualization:

```
/aws/traffic-analysis/anomalies
/aws/traffic-analysis/alerts
/aws/traffic-analysis/metrics
```

### SOAR Webhook Configuration
Configure SOAR event listener to receive traffic alerts:

```json
{
  "name": "Traffic Anomaly Detector",
  "endpoint": "/webhook",
  "authentication": "api_key",
  "actions": [
    "block_ip",
    "alert_soc",
    "start_investigation",
    "quarantine_traffic"
   ]
}
```

## Usage Examples

### Basic Traffic Analysis
```bash
# Capture 1 hour of baseline
./collect_baseline.sh eth0 ./baselines 3600

# Analyze recent traffic
python3 anomaly_detector.py /tmp/traffic.pcap \
  --baseline baselines/baseline_stats.json \
  --output analysis_report.json
```

### Continuous Monitoring
```bash
# Create cron job for 24/7 monitoring
0 * * * * /path/to/collect_baseline.sh eth0 /data/baselines 3600 && \
  python3 /path/to/anomaly_detector.py /data/current_traffic.pcap \
    --baseline /data/baselines/latest.json \
    --output /data/reports/hourly_$(date +%Y%m%d_%H).json \
    --webhook http://soar:8000/webhook
```

### Integration with SOAR
```bash
# Send alerts to SOAR for automated response
python3 anomaly_detector.py traffic.pcap \
  --webhook http://soar-server:8000/attack_response/traffic_anomaly
```

## Alert Examples

### Port Scan Alert
```json
{
  "type": "SECURITY_ALERT",
  "anomaly_type": "PORT_SCAN",
  "message": "Potential port scans from 2 source IPs",
  "severity": "HIGH",
  "recommended_action": "Investigate source IP(s). Consider blocking if malicious.",
  "timestamp": "2025-03-29T10:15:23Z",
  "details": {
    "scans": [
      {
        "source_ip": "192.168.1.100",
        "unique_ports": 156,
        "ports": [22, 23, 25, 53, 80, 443, ...]
      }
    ]
  }
}
```

### Anomaly Score Alert
```json
{
  "type": "SECURITY_ALERT",
  "anomaly_type": "HIGH_ANOMALY_SCORE",
  "message": "High anomaly score: 75/100",
  "severity": "HIGH",
  "recommended_action": "Escalate to SOAR system for automated response.",
  "anomaly_factors": [
    "Excessive ICMP traffic (23%)",
    "Traffic on 12 unusual ports",
    "Potential port scan activity"
  ]
}
```

## Metrics & Dashboards

CloudWatch metrics available:
- `TrafficAnomaly/HighScoreDetections` - Count of high anomaly detections
- `TrafficAnomaly/PortScans` - Number of port scan events
- `TrafficAnomaly/AbnormalPorts` - Count of unusual port detections
- `TrafficAnomaly/AlertsSent` - Number of alerts to SOAR

## Performance Considerations

- **Baseline Duration**: Minimum 24 hours recommended for accurate baselines
- **PCAP File Size**: Process compressed pcap files to reduce I/O
- **Webhook Response**: SOAR webhook should respond within 5 seconds
- **Storage**: Retain baselines for monthly/quarterly trend analysis

## Troubleshooting

### tcpdump Permission Denied
```bash
sudo setcap cap_net_raw=ep /usr/sbin/tcpdump
```

### Webhook Connection Failed
- Verify SOAR server is running
- Check firewall rules allow traffic on webhook port
- Validate webhook URL format

### Missing Packets
- Ensure interface name is correct (`ip link show`)
- Check packet buffer size: `sysctl net.core.rmem_max`
- May need to run with `sudo` privileges

## Security Notes

- Store baseline files securely (sensitive network profile)
- Webhook credentials should use API keys, not plain text passwords
- Consider deploying in isolated monitoring network
- Regularly rotate baseline data (quarterly minimum)

## Future Enhancements

- Machine learning-based anomaly detection
- Integration with threat intel feeds
- Encrypted traffic analysis (JA3 fingerprinting)
- DDoS detection and mitigation
- Geographic IP analysis
