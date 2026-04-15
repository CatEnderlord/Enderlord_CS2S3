#!/usr/bin/env python3
"""
Traffic Anomaly Detection Engine
Analyzes network packets from pcap files and detects anomalous patterns
"""

import json
import os
import sys
import argparse
import subprocess
from datetime import datetime
from collections import defaultdict
import statistics

class TrafficAnalyzer:
    def __init__(self, baseline_file: str = None):
        """Initialize traffic analyzer with optional baseline"""
        self.baseline = self._load_baseline(baseline_file) if baseline_file else {}
        self.anomalies = []
        self.alerts = []
        
    def _load_baseline(self, baseline_file: str) -> dict:
        """Load baseline traffic statistics"""
        if os.path.exists(baseline_file):
            try:
                with open(baseline_file, 'r') as f:
                    return json.load(f)
            except:
                print(f"[WARN] Failed to load baseline from {baseline_file}")
                return {}
        return {}
    
    def analyze_pcap(self, pcap_file: str) -> dict:
        """Analyze pcap file for anomalies"""
        if not os.path.exists(pcap_file):
            raise FileNotFoundError(f"PCAP file not found: {pcap_file}")
        
        print(f"[INFO] Analyzing traffic from {pcap_file}")
        
        # Extract packet statistics using tshark
        stats = self._extract_statistics(pcap_file)
        
        # Detect anomalies
        self._detect_anomalies(stats)
        
        # Generate alerts
        self._generate_alerts(stats)
        
        return {
            'statistics': stats,
            'anomalies': self.anomalies,
            'alerts': self.alerts,
            'timestamp': datetime.utcnow().isoformat()
        }
    
    def _extract_statistics(self, pcap_file: str) -> dict:
        """Extract traffic statistics from pcap file"""
        stats = {
            'total_packets': 0,
            'protocol_distribution': {},
            'top_ports': defaultdict(int),
            'top_ips': defaultdict(int),
            'packet_sizes': [],
            'abnormal_ports': [],
            'suspicious_protocols': [],
            'port_scans': [],
            'anomaly_score': 0
        }
        
        try:
            # Count total packets
            result = subprocess.run(
                ['tcpdump', '-r', pcap_file, '-q'],
                capture_output=True,
                text=True
            )
            stats['total_packets'] = len(result.stdout.strip().split('\n'))
            
            # Protocol distribution
            for proto in ['TCP', 'UDP', 'ICMP', 'DNS', 'HTTP', 'HTTPS', 'FTP', 'SSH']:
                result = subprocess.run(
                    ['tshark', '-r', pcap_file, '-Y', proto.lower(), '-q'],
                    capture_output=True,
                    text=True
                )
                count = len(result.stdout.strip().split('\n')) if result.stdout else 0
                if count > 0:
                    stats['protocol_distribution'][proto] = count
            
            # Identify abnormal ports
            # Common ports: 80, 443, 22, 53, 25, 587, 3306, 5432, 8080
            common_ports = {80, 443, 22, 53, 25, 587, 3306, 5432, 8080, 3389, 139, 445}
            
            # Extract unique ports using tshark
            result = subprocess.run(
                ['tshark', '-r', pcap_file, '-Tfields', '-e', 'tcp.dstport'],
                capture_output=True,
                text=True
            )
            ports = set(filter(None, result.stdout.strip().split('\n')))
            
            for port in ports:
                try:
                    port_num = int(port)
                    if port_num not in common_ports and port_num < 5000:
                        stats['abnormal_ports'].append(port_num)
                except ValueError:
                    pass
            
            # Detect port scans (multiple different ports from same IP)
            result = subprocess.run(
                ['tshark', '-r', pcap_file, '-Tfields', '-e', 'ip.src', '-e', 'tcp.dstport'],
                capture_output=True,
                text=True
            )
            
            port_scans = defaultdict(set)
            for line in result.stdout.strip().split('\n'):
                parts = line.split('\t')
                if len(parts) == 2:
                    src_ip, dst_port = parts
                    try:
                        port_scans[src_ip].add(int(dst_port))
                    except ValueError:
                        pass
            
            # Flag IPs with port scans (>10 different ports)
            for src_ip, ports in port_scans.items():
                if len(ports) > 10:
                    stats['port_scans'].append({
                        'source_ip': src_ip,
                        'unique_ports': len(ports),
                        'ports': sorted(list(ports))[:20]  # Top 20 ports
                    })
            
            # Calculate anomaly score
            stats['anomaly_score'] = self._calculate_anomaly_score(stats)
            
        except Exception as e:
            print(f"[ERROR] Failed to extract statistics: {e}")
        
        return stats
    
    def _calculate_anomaly_score(self, stats: dict) -> float:
        """Calculate overall anomaly score (0-100)"""
        score = 0
        
        # Check for abnormal ports
        if stats['abnormal_ports']:
            score += len(stats['abnormal_ports']) * 2
        
        # Check for port scans
        if stats['port_scans']:
            score += len(stats['port_scans']) * 15
        
        # Check for unusual protocols
        if 'ICMP' in stats['protocol_distribution'] and \
           stats['protocol_distribution']['ICMP'] > stats['total_packets'] * 0.2:
            score += 10
        
        # Check if UDP > TCP (unusual for normal traffic)
        tcp_count = stats['protocol_distribution'].get('TCP', 0)
        udp_count = stats['protocol_distribution'].get('UDP', 0)
        if udp_count > tcp_count * 2:
            score += 5
        
        return min(100, score)
    
    def _detect_anomalies(self, stats: dict):
        """Detect network anomalies"""
        self.anomalies = []
        
        # Anomaly 1: Abnormal ports detected
        if stats['abnormal_ports']:
            self.anomalies.append({
                'type': 'ABNORMAL_PORTS',
                'severity': 'MEDIUM',
                'description': f"Traffic on {len(stats['abnormal_ports'])} unusual ports detected",
                'ports': stats['abnormal_ports']
            })
        
        # Anomaly 2: Port scans detected
        if stats['port_scans']:
            self.anomalies.append({
                'type': 'PORT_SCAN',
                'severity': 'HIGH',
                'description': f"Potential port scans from {len(stats['port_scans'])} source IPs",
                'scans': stats['port_scans']
            })
        
        # Anomaly 3: Unusual protocol distribution
        if 'ICMP' in stats['protocol_distribution']:
            icmp_ratio = stats['protocol_distribution']['ICMP'] / max(stats['total_packets'], 1)
            if icmp_ratio > 0.2:
                self.anomalies.append({
                    'type': 'EXCESSIVE_ICMP',
                    'severity': 'MEDIUM',
                    'description': f"Excessive ICMP traffic ({icmp_ratio*100:.1f}%)",
                    'icmp_count': stats['protocol_distribution']['ICMP'],
                    'icmp_ratio': icmp_ratio
                })
        
        # Anomaly 4: High anomaly score
        if stats['anomaly_score'] > 30:
            self.anomalies.append({
                'type': 'HIGH_ANOMALY_SCORE',
                'severity': 'HIGH' if stats['anomaly_score'] > 60 else 'MEDIUM',
                'description': f"High anomaly score: {stats['anomaly_score']}/100",
                'score': stats['anomaly_score']
            })
    
    def _generate_alerts(self, stats: dict):
        """Generate actionable alerts"""
        self.alerts = []
        
        for anomaly in self.anomalies:
            if anomaly['severity'] == 'HIGH':
                self.alerts.append({
                    'type': 'SECURITY_ALERT',
                    'anomaly_type': anomaly['type'],
                    'message': anomaly['description'],
                    'timestamp': datetime.utcnow().isoformat(),
                    'recommended_action': self._get_recommended_action(anomaly['type'])
                })
    
    def _get_recommended_action(self, anomaly_type: str) -> str:
        """Get recommended action for anomaly type"""
        actions = {
            'PORT_SCAN': 'Investigate source IP(s). Consider blocking if malicious.',
            'ABNORMAL_PORTS': 'Review services on unusual ports. Block if unauthorized.',
            'EXCESSIVE_ICMP': 'Investigate ICMP traffic source. May indicate reconnaissance.',
            'HIGH_ANOMALY_SCORE': 'Escalate to SOAR system for automated response.'
        }
        return actions.get(anomaly_type, 'Investigate anomaly')
    
    def save_report(self, report: dict, output_file: str):
        """Save analysis report to file"""
        with open(output_file, 'w') as f:
            json.dump(report, f, indent=2, default=str)
        print(f"[INFO] Report saved to {output_file}")
    
    def send_to_soar(self, report: dict, webhook_url: str = None):
        """Send alerts to SOAR system via webhook"""
        if not webhook_url:
            webhook_url = os.getenv('SOAR_WEBHOOK_URL', 'http://localhost:8000/webhook')
        
        if report['alerts']:
            try:
                import requests
                response = requests.post(
                    webhook_url,
                    json={
                        'source': 'traffic_anomaly_detector',
                        'alerts': report['alerts'],
                        'statistics': report['statistics'],
                        'timestamp': report['timestamp']
                    },
                    timeout=5
                )
                print(f"[INFO] Sent {len(report['alerts'])} alerts to SOAR system")
                print(f"[INFO] Response: {response.status_code}")
            except Exception as e:
                print(f"[ERROR] Failed to send alerts to SOAR: {e}")


def main():
    parser = argparse.ArgumentParser(description='Traffic Anomaly Detection Engine')
    parser.add_argument('pcap_file', help='PCAP file to analyze')
    parser.add_argument('--baseline', help='Baseline statistics file')
    parser.add_argument('--output', help='Output report file')
    parser.add_argument('--webhook', help='SOAR webhook URL for alerts')
    
    args = parser.parse_args()
    
    # Initialize analyzer
    analyzer = TrafficAnalyzer(baseline_file=args.baseline)
    
    # Analyze pcap
    try:
        report = analyzer.analyze_pcap(args.pcap_file)
        
        # Save report
        if args.output:
            analyzer.save_report(report, args.output)
        
        # Send to SOAR
        analyzer.send_to_soar(report, webhook_url=args.webhook)
        
        # Print summary
        print("\n[SUMMARY]")
        print(f"Total packets: {report['statistics']['total_packets']}")
        print(f"Anomalies detected: {len(report['anomalies'])}")
        print(f"Alerts generated: {len(report['alerts'])}")
        print(f"Anomaly score: {report['statistics']['anomaly_score']}/100")
        
        # Print alerts
        if report['alerts']:
            print("\n[ALERTS]")
            for alert in report['alerts']:
                print(f"- {alert['anomaly_type']}: {alert['message']}")
                print(f"  Action: {alert['recommended_action']}")
        
        return 0 if not report['alerts'] else 1
        
    except Exception as e:
        print(f"[ERROR] {e}", file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
