#!/bin/bash
# Grafana Installation - Default Setup
# Installs Grafana with default settings - all configuration done manually

set -e

echo "Starting Grafana installation..."

# Update and install Grafana
apt-get update
apt-get install -y apt-transport-https software-properties-common wget

mkdir -p /etc/apt/keyrings/
wget -q -O - https://apt.grafana.com/gpg.key | gpg --dearmor | sudo tee /etc/apt/keyrings/grafana.gpg > /dev/null
echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" | sudo tee /etc/apt/sources.list.d/grafana.list

apt-get update
apt-get install -y grafana

# Enable and start Grafana
systemctl enable grafana-server
systemctl start grafana-server

echo "Grafana installation complete!"
echo ""
echo "Access Grafana at: http://10.2.40.6:3000"
echo "Default credentials: admin / admin"
echo ""
echo "Next steps (manual):"
echo "1. Login to Grafana"
echo "2. Install CloudWatch datasource plugin"
echo "3. Install SQL datasource plugin"
echo "4. Import dashboard.json from v1/dev/grafana/"
