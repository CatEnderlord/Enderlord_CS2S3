#!/usr/bin/env python3
"""
Rule Engine for SOAR System
Processes security events and triggers automated response actions.
"""

import os
import logging
import json
import sys
import threading
import time
import queue
from datetime import datetime
from http.server import HTTPServer, BaseHTTPRequestHandler, ThreadingHTTPServer
import boto3
from botocore.exceptions import ClientError

# Setup logging - simple, let Docker/ECS handle output
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# Startup marker
logger.info("STARTUP: Initializing Rule Engine")

# AWS clients - lazy initialized
_sqs_client = None
_sns_client = None
_lambda_client = None

def get_sqs_client():
    """Lazy initialize SQS client"""
    global _sqs_client
    if _sqs_client is None:
        _sqs_client = boto3.client('sqs')
    return _sqs_client

def get_sns_client():
    """Lazy initialize SNS client"""
    global _sns_client
    if _sns_client is None:
        _sns_client = boto3.client('sns')
    return _sns_client

def get_lambda_client():
    """Lazy initialize Lambda client"""
    global _lambda_client
    if _lambda_client is None:
        _lambda_client = boto3.client('lambda')
    return _lambda_client

# Configuration
QUEUE_URL = os.getenv('QUEUE_URL')
SNS_TOPIC_ARN = os.getenv('SNS_TOPIC_ARN')
BLOCK_IP_LAMBDA_NAME = os.getenv('BLOCK_IP_LAMBDA_NAME', 'dev-soar-block-ip-action')
PORT = int(os.getenv('PORT', 8001))
LOG_LEVEL = os.getenv('LOG_LEVEL', 'INFO')

# Event queue for internal processing
event_queue = queue.Queue()

class RuleEngineHandler(BaseHTTPRequestHandler):
    """HTTP request handler for rule engine"""
    
    def do_GET(self):
        """Handle GET requests for health checks"""
        if self.path == '/health':
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            self.wfile.write(b'{"status":"OK"}')
            logger.debug("Health check responded")
        else:
            self.send_response(404)
            self.end_headers()
    
    def do_POST(self):
        """Handle POST requests with security events"""
        try:
            if self.path == '/process':
                content_length = int(self.headers.get('Content-Length', 0))
                if content_length == 0:
                    self.send_response(400)
                    self.send_header('Content-Type', 'application/json')
                    self.end_headers()
                    self.wfile.write(b'{"error":"Empty body"}')
                    return
                
                body = self.rfile.read(content_length)
                event = json.loads(body.decode('utf-8'))
                
                logger.info(f"Received event for processing: {event}")
                
                # Enqueue the event
                event_queue.put(event)
                
                # Send response
                self.send_response(200)
                self.send_header('Content-Type', 'application/json')
                self.end_headers()
                response = {'status': 'queued', 'event_id': event.get('id', 'unknown')}
                self.wfile.write(json.dumps(response).encode())
            else:
                self.send_response(404)
                self.end_headers()
        except json.JSONDecodeError:
            logger.error("Invalid JSON received")
            self.send_response(400)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            response = {'error': 'Invalid JSON'}
            self.wfile.write(json.dumps(response).encode())
        except Exception as e:
            logger.error(f"Error processing event: {str(e)}")
            self.send_response(500)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            response = {'error': str(e)}
            self.wfile.write(json.dumps(response).encode())
    
    def log_message(self, format, *args):
        """Suppress default logging"""
        pass

class SecurityRule:
    """Base class for security rules"""
    
    def __init__(self, name, priority=1):
        self.name = name
        self.priority = priority
    
    def matches(self, event):
        """Check if event matches this rule"""
        raise NotImplementedError
    
    def execute(self, event):
        """Execute the rule's action"""
        raise NotImplementedError

class UnauthorizedAccessRule(SecurityRule):
    """Rule for detecting unauthorized access attempts"""
    
    def __init__(self):
        super().__init__("Unauthorized Access Detection", priority=1)
    
    def matches(self, event):
        """Match on UnauthorizedOperation errors"""
        payload = event.get('event', event)
        detail = payload.get('detail', {})
        error_code = detail.get('errorCode')
        return error_code in ['UnauthorizedOperation', 'AccessDenied', 'UnauthorizedAccess']
    
    def execute(self, event):
        """Send email alert"""
        logger.info(f"Unauthorized access detected: {event}")
        try:
            if SNS_TOPIC_ARN:
                get_sns_client().publish(
                    TopicArn=SNS_TOPIC_ARN,
                    Subject='[SOAR Alert] Unauthorized Access Attempt',
                    Message=json.dumps(event, indent=2)
                )
            logger.info("Email alert sent via SNS")
            return {'action': 'email_sent', 'status': 'success'}
        except Exception as e:
            logger.error(f"Error sending email: {str(e)}")
            return {'action': 'email_sent', 'status': 'failed', 'error': str(e)}

class APIAbuseRule(SecurityRule):
    """Rule for detecting API abuse patterns"""
    
    def __init__(self):
        super().__init__("API Abuse Detection", priority=2)
        self.attempt_threshold = 5
    
    def matches(self, event):
        """Match on multiple failed requests from same source"""
        payload = event.get('event', event)
        detail = payload.get('detail', {})
        user_agent = detail.get('userAgent', '')
        error_code = detail.get('errorCode')
        
        # Detect potential bot/automated attack patterns
        suspicious_agents = ['curl', 'wget', 'python', 'scanner']
        return any(agent in user_agent.lower() for agent in suspicious_agents) and error_code
    
    def execute(self, event):
        """Block IP and send alert"""
        logger.info(f"API abuse detected: {event}")
        payload = event.get('event', event)
        detail = payload.get('detail', {})
        source_ip = detail.get('sourceIPAddress')
        
        # Trigger Lambda for IP blocking
        try:
            get_lambda_client().invoke(
                FunctionName=BLOCK_IP_LAMBDA_NAME,
                InvocationType='Event',
                Payload=json.dumps({
                    "action": "block",
                    "ip_address": source_ip,
                    "description": "Blocked by API Abuse Detection"
                })
            )
            logger.info(f"Lambda invoked to block IP: {source_ip}")
            return {'action': 'ip_blocked', 'ip': source_ip, 'status': 'success'}
        except Exception as e:
            logger.error(f"Error invoking Lambda: {str(e)}")
            return {'action': 'ip_blocked', 'status': 'failed', 'error': str(e)}

class SuspiciousActivityRule(SecurityRule):
    """Rule for detecting suspicious activities"""
    
    def __init__(self):
        super().__init__("Suspicious Activity Detection", priority=3)
    
    def matches(self, event):
        """Match on suspicious events"""
        payload = event.get('event', event)
        detail = payload.get('detail', {})
        event_name = detail.get('eventName', '').lower()
        
        suspicious_events = ['delete', 'terminate', 'remove', 'modify', 'create']
        return any(action in event_name for action in suspicious_events)
    
    def execute(self, event):
        """Log and alert"""
        logger.info(f"Suspicious activity detected: {event}")
        try:
            if SNS_TOPIC_ARN:
                get_sns_client().publish(
                    TopicArn=SNS_TOPIC_ARN,
                    Subject='[SOAR Alert] Suspicious Activity Detected',
                    Message=json.dumps(event, indent=2)
                )
            logger.info("Suspicious activity alert sent")
            return {'action': 'alert_sent', 'status': 'success'}
        except Exception as e:
            logger.error(f"Error sending alert: {str(e)}")
            return {'action': 'alert_sent', 'status': 'failed', 'error': str(e)}

class GrafanaAuthFailureRule(SecurityRule):
    """Rule for detecting Grafana Auth Failures via Webhook"""
    
    def __init__(self):
        super().__init__("Grafana Auth Failure Detection", priority=4)
    
    def matches(self, event):
        """Match on Grafana Alert Webhook payload"""
        payload = event.get('event', event)
        # Grafana alerting payload has "status" and "alerts" array
        status = payload.get('status', '')
        alerts = payload.get('alerts', [])
        
        # Check if any of the alerts are titled "High failed logins" or "Block IPs on Grafana Auth Failures"
        if status == 'firing' and isinstance(alerts, list):
            for alert in alerts:
                labels = alert.get('labels', {})
                name_to_check = labels.get('alertname', '').lower() + labels.get('rulename', '').lower()
                if 'auth-failure' in name_to_check or 'failed logins' in name_to_check:
                    return True
        return False
    
    def execute(self, event):
        """Block IP and send alert"""
        payload = event.get('event', event)
        logger.info(f"Grafana Auth Failure Webhook detected: {payload}")
        
        # Try to extract IP from annotations or labels
        ip_to_block = None
        alerts = payload.get('alerts', [])
        if alerts:
            # Iterate over all alerts to find valid IP
            for alert in alerts:
                labels = alert.get('labels', {})
                if 'ip_address' in labels:
                    ip_to_block = labels['ip_address']
                    break
                elif 'remote_addr' in labels:
                    ip_to_block = labels['remote_addr']
                    break
        
        # Abort if no valid IP found
        if not ip_to_block:
            error_msg = "No valid IP address found in Grafana alert payload"
            logger.error(error_msg)
            return {'action': 'ip_blocked', 'status': 'failed', 'error': error_msg}
        
        try:
            get_lambda_client().invoke(
                FunctionName=BLOCK_IP_LAMBDA_NAME,
                InvocationType='Event',
                Payload=json.dumps({
                    "action": "block",
                    "ip_address": ip_to_block,
                    "description": "Blocked by Grafana Automated Alert"
                })
            )
            logger.info(f"Lambda invoked from Grafana Alert to block IP: {ip_to_block}")
            return {'action': 'ip_blocked', 'ip': ip_to_block, 'status': 'success'}
        except Exception as e:
            logger.error(f"Error invoking Lambda from Grafana alert: {str(e)}")
            return {'action': 'ip_blocked', 'status': 'failed', 'error': str(e)}

class RuleEngine:
    """Rule engine for processing security events"""
    
    def __init__(self):
        self.rules = [
            UnauthorizedAccessRule(),
            APIAbuseRule(),
            SuspiciousActivityRule(),
            GrafanaAuthFailureRule()
        ]
        # Sort by priority
        self.rules.sort(key=lambda r: r.priority)
    
    def process_event(self, event):
        """Process an event with all rules"""
        logger.info(f"Processing event: {event}")
        results = []
        
        for rule in self.rules:
            try:
                if rule.matches(event):
                    logger.info(f"Rule matched: {rule.name}")
                    result = rule.execute(event)
                    results.append({
                        'rule': rule.name,
                        'result': result
                    })
            except Exception as e:
                logger.error(f"Error executing rule {rule.name}: {str(e)}")
                results.append({
                    'rule': rule.name,
                    'status': 'failure',
                    'error': str(e)
                })
        
        return results

# Global rule engine instance
rule_engine = RuleEngine()

def process_internal_queue():
    """Process events from the internal HTTP POST queue"""
    while True:
        try:
            event = event_queue.get()
            logger.info(f"Processing internal HTTP message: {event}")
            rule_engine.process_event(event)
            event_queue.task_done()
        except Exception as e:
            logger.error(f"Error processing internal queue event: {str(e)}")

def process_queue():
    """Process events from the SQS queue"""
    while True:
        try:
            # Receive message from queue with polling
            response = get_sqs_client().receive_message(
                QueueUrl=QUEUE_URL,
                MaxNumberOfMessages=10,
                WaitTimeSeconds=15
            )
            
            if 'Messages' not in response:
                logger.debug("No messages in queue")
                continue
            
            for message in response['Messages']:
                try:
                    event = json.loads(message['Body'])
                    logger.info(f"Processing SQS message: {event}")
                    
                    # Process with rule engine
                    results = rule_engine.process_event(event)
                    
                    # Delete message from queue
                    get_sqs_client().delete_message(
                        QueueUrl=QUEUE_URL,
                        ReceiptHandle=message['ReceiptHandle']
                    )
                    logger.info(f"Message processed and deleted: {results}")
                    
                except Exception as e:
                    logger.error(f"Error processing message: {str(e)}")
                    # Send alert to SNS for critical failures
                    if SNS_TOPIC_ARN:
                        try:
                            get_sns_client().publish(
                                TopicArn=SNS_TOPIC_ARN,
                                Subject='[SOAR CRITICAL] Rule Engine Processing Failure',
                                Message=f"Failed to process SQS message: {str(e)}\n\nMessage: {message.get('Body', 'N/A')}"
                            )
                        except Exception as sns_e:
                            logger.error(f"Failed to send SNS alert: {str(sns_e)}")
                    # Do NOT delete message - let it retry or go to DLQ
                    # Change visibility timeout to retry later
                    try:
                        get_sqs_client().change_message_visibility(
                            QueueUrl=QUEUE_URL,
                            ReceiptHandle=message['ReceiptHandle'],
                            VisibilityTimeout=60  # Retry after 1 minute
                        )
                        logger.info("Message visibility timeout changed for retry")
                    except Exception as vis_e:
                        logger.error(f"Failed to change message visibility: {str(vis_e)}")
                    
        except Exception as e:
            logger.error(f"Error receiving from queue: {str(e)}")
            time.sleep(5)

def main():
    """Main function"""
    logger.info("Starting SOAR Rule Engine")
    logger.info(f"Queue URL: {QUEUE_URL}")
    logger.info(f"SNS Topic ARN: {SNS_TOPIC_ARN}")
    logger.info(f"Port: {PORT}")
    
    try:
        # Create threaded server
        server = ThreadingHTTPServer(('0.0.0.0', PORT), RuleEngineHandler)
        logger.info(f"[OK] HTTP server created on port {PORT}")
        
        # Start queue processor thread BEFORE serving (non-blocking)
        if QUEUE_URL:
            logger.info("Starting queue processor thread...")
            processor_thread = threading.Thread(target=process_queue, daemon=True)
            processor_thread.start()
            logger.info("[OK] Queue processor thread started")
        else:
            logger.warning("QUEUE_URL not set - SQS events won't be processed")
            
        logger.info("Starting internal queue processor thread...")
        internal_thread = threading.Thread(target=process_internal_queue, daemon=True)
        internal_thread.start()
        logger.info("[OK] Internal queue processor thread started")
        
        logger.info(f"[OK] Starting server - listening for requests...")
        server.serve_forever()
        
    except Exception as e:
        logger.error(f"FATAL ERROR: {e}")
        import traceback
        logger.error(traceback.format_exc())
        sys.exit(1)

if __name__ == '__main__':
    main()
