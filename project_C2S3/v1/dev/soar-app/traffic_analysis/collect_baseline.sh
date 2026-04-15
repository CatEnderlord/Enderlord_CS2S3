#!/bin/bash
# Traffic Baseline Collection Script
# Captures network packets and establishes baseline traffic patterns

set -e

INTERFACE="${1:-eth0}"
OUTPUT_DIR="${2:-traffic_baselines}"
DURATION="${3:-86400}"  # Default 24 hours
PCAP_FILE="${OUTPUT_DIR}/baseline_$(date +%Y%m%d_%H%M%S).pcap"

# Create output directory
mkdir -p "${OUTPUT_DIR}"

echo "[INFO] Starting traffic baseline collection"
echo "[INFO] Interface: ${INTERFACE}"
echo "[INFO] Duration: ${DURATION} seconds"
echo "[INFO] Output file: ${PCAP_FILE}"

# Check if tcpdump is installed
if ! command -v tcpdump &> /dev/null; then
    echo "[ERROR] tcpdump not found. Installing..."
    sudo apt-get update && sudo apt-get install -y tcpdump
fi

# Capture traffic
echo "[INFO] Capturing packets..."
sudo tcpdump -i ${INTERFACE} -w ${PCAP_FILE} \
    -G 3600 \
    -z gzip \
    -a \
    "tcp or udp" &

TCPDUMP_PID=$!
echo "[INFO] tcpdump PID: ${TCPDUMP_PID}"

# Collect baseline for specified duration
sleep ${DURATION}

# Stop tcpdump
echo "[INFO] Stopping tcpdump..."
sudo kill ${TCPDUMP_PID} 2>/dev/null || true

# Generate baseline statistics
echo "[INFO] Generating baseline statistics..."

STATS_FILE="${OUTPUT_DIR}/baseline_stats_$(date +%Y%m%d_%H%M%S).json"

# Use tshark to analyze packets
if command -v tshark &> /dev/null; then
    {
        echo "{"
        echo '  "total_packets": '$(sudo tcpdump -r ${PCAP_FILE} 2>/dev/null | wc -l)','
        echo '  "protocols": {'
        echo '    "tcp": '$(sudo tshark -r ${PCAP_FILE} -Y 'tcp' 2>/dev/null | wc -l)','
        echo '    "udp": '$(sudo tshark -r ${PCAP_FILE} -Y 'udp' 2>/dev/null | wc -l)','
        echo '    "icmp": '$(sudo tshark -r ${PCAP_FILE} -Y 'icmp' 2>/dev/null | wc -l)','
        echo '    "dns": '$(sudo tshark -r ${PCAP_FILE} -Y 'dns' 2>/dev/null | wc -l)''
        echo '  },'
        echo '  "capture_file": "'${PCAP_FILE}'",'
        echo '  "timestamp": "'$(date -u +%Y-%m-%dT%H:%M:%SZ)'"'
        echo "}"
    } | tee ${STATS_FILE}
else
    echo "[WARN] tshark not found. Installing wireshark-common..."
    sudo apt-get install -y wireshark-common
fi

echo "[INFO] Baseline collection complete"
echo "[INFO] Statistics saved to: ${STATS_FILE}"
echo "[INFO] Compressed pcap: ${PCAP_FILE}.gz"
