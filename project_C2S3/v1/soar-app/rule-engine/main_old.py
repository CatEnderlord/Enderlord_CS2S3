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
from datetime import datetime
import boto3
from fastapi import FastAPI
from fastapi.responses import JSONResponse
import uvicorn

# Setup logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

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
PORT = int(os.getenv('PORT', 8001))
LOG_LEVEL = os.getenv('LOG_LEVEL', 'INFO')

# FastAPI app
app = FastAPI(title="SOAR Rule Engine")

@app.get("/health")
async def health_check():
    """Health check endpoint"""
    return {"status": "OK"}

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
        detail = event.get('detail', {})
        error_code = detail.get('errorCode')
        return error_code in ['UnauthorizedOperation', 'AccessDenied', 'UnauthorizedAccess']
    
    def execute(self, event):
        """Send email alert"""
        logger.info(f"Unauthorized access detected: {event}")
        try:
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
        # This is a simplified rule - in production, you'd track request counts
        detail = event.get('detail', {})
        user_agent = detail.get('userAgent', '')
        error_code = detail.get('errorCode')
        
        # Detect potential bot/automated attack patterns
        suspicious_agents = ['curl', 'wget', 'python', 'scanner']
        return any(agent in user_agent.lower() for agent in suspicious_agents) and error_code
    
    def execute(self, event):
        """Block IP and send alert"""
        logger.info(f"API abuse detected: {event}")
        detail = event.get('detail', {})
        source_ip = detail.get('sourceIPAddress')
        
        # Trigger Lambda for IP blocking
        try:
            get_lambda_client().invoke(
                FunctionName='dev-soar-block-ip-action',
                InvocationType='Event',
                Payload=json.dumps(event)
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
        detail = event.get('detail', {})
        event_name = detail.get('eventName', '').lower()
        
        suspicious_events = ['delete', 'terminate', 'remove', 'modify', 'create']
        return any(action in event_name for action in suspicious_events)
    
    def execute(self, event):
        """Log and alert"""
        logger.info(f"Suspicious activity detected: {event}")
        try:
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

class RuleEngine:
    """Rule engine for processing security events"""
    
    def __init__(self):
        self.rules = [
            UnauthorizedAccessRule(),
            APIAbuseRule(),
            SuspiciousActivityRule()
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
                    'error': str(e)
                })
        
        return results

def process_queue():
    """Continuously process events from SQS queue"""
    engine = RuleEngine()
    logger.info("Rule engine started, processing queue")
    
    while True:
        try:
            # Receive messages from queue
            response = get_sqs_client().receive_message(
                QueueUrl=QUEUE_URL,
                MaxNumberOfMessages=1,
                WaitTimeSeconds=20
            )
            
            messages = response.get('Messages', [])
            
            for message in messages:
                try:
                    event_data = json.loads(message['Body'])
                    logger.info(f"Received message: {message['MessageId']}")
                    
                    # Process event
                    results = engine.process_event(event_data)
                    
                    # Delete message from queue after processing
                    get_sqs_client().delete_message(
                        QueueUrl=QUEUE_URL,
                        ReceiptHandle=message['ReceiptHandle']
                    )
                    
                    logger.info(f"Message processed, results: {results}")
                    
                except json.JSONDecodeError:
                    logger.error("Invalid JSON in message")
                    get_sqs_client().delete_message(
                        QueueUrl=QUEUE_URL,
                        ReceiptHandle=message['ReceiptHandle']
                    )
                except Exception as e:
                    logger.error(f"Error processing message: {str(e)}")
        
        except Exception as e:
            logger.error(f"Error receiving from queue: {str(e)}")
            time.sleep(5)

def main():
    """Main function"""
    logger.info("Starting SOAR Rule Engine")
    logger.info(f"Queue URL: {QUEUE_URL}")
    logger.info(f"SNS Topic: {SNS_TOPIC_ARN}")
    logger.info(f"Port: {PORT}")
    
    try:
        # Start queue processor thread BEFORE server (doesn't block)
        if QUEUE_URL and SNS_TOPIC_ARN:
            logger.info("Starting queue processor thread...")
            processor_thread = threading.Thread(target=process_queue, daemon=True)
            processor_thread.start()
            logger.info("✓ Queue processor started")
        else:
            logger.warning("Required environment variables not set - queue processor disabled")
        
        logger.info(f"✓ Starting Uvicorn server on 0.0.0.0:{PORT}...")
        uvicorn.run(
            app,
            host="0.0.0.0",
            port=PORT,
            log_level="info",
            access_log=False
        )
        
    except Exception as e:
        logger.error(f"FATAL ERROR: {e}")
        logger.error(f"Error type: {type(e).__name__}")
        import traceback
        logger.error(traceback.format_exc())
        sys.exit(1)

if __name__ == '__main__':
    main()
