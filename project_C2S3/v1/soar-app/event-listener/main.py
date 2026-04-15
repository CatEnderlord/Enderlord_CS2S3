#!/usr/bin/env python3
"""
Event Listener for SOAR System - Simple HTTP Server
Listens for security events and forwards them to the queue for processing.
"""

import os
import logging
import json
import sys
import threading
import queue
import time
from datetime import datetime
from http.server import HTTPServer, BaseHTTPRequestHandler, ThreadingHTTPServer
import boto3

# Setup logging - simple, let Docker/ECS handle output
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# Startup marker
logger.info("STARTUP: Initializing Event Listener")

# Configuration
QUEUE_URL = os.getenv('QUEUE_URL')
PORT = int(os.getenv('PORT', 8000))
LOG_LEVEL = os.getenv('LOG_LEVEL', 'INFO')

# AWS clients - lazy initialized to avoid blocking health checks
_sqs_client = None

def get_sqs_client():
    """Lazy initialize SQS client"""
    global _sqs_client
    if _sqs_client is None:
        _sqs_client = boto3.client('sqs')
    return _sqs_client

# Event queue for internal processing
event_queue = queue.Queue()

class EventListenerHandler(BaseHTTPRequestHandler):
    """HTTP request handler for receiving events"""
    
    def do_GET(self):
        """Handle GET requests for health checks and info"""
        if self.path == '/health':
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            self.wfile.write(b'{"status":"OK"}')
            logger.debug("Health check responded")
        elif self.path == '/' or self.path == '':
            # Return API info for root path
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            info = {
                "service": "SOAR Event Listener",
                "version": "1.0",
                "endpoints": {
                    "GET /health": "Health check endpoint",
                    "POST /": "Submit security events (requires JSON body with event data)",
                    "POST /any-path": "Events can be posted to any path"
                },
                "example_event": {
                    "id": "event-001",
                    "alert_type": "unauthorized_access",
                    "severity": "high",
                    "source_ip": "192.168.1.100"
                },
                "queue_url": QUEUE_URL if QUEUE_URL else "Not configured"
            }
            self.wfile.write(json.dumps(info, indent=2).encode())
            logger.debug("API info responded to GET /")
        else:
            self.send_response(404)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            self.wfile.write(b'{"error":"Path not found. Use GET / or GET /health"}')
            logger.debug(f"404 - Path not found: {self.path}")
    
    def do_POST(self):
        """Handle POST requests with security events"""
        try:
            content_length = int(self.headers.get('Content-Length', 0))
            if content_length == 0:
                self.send_response(400)
                self.send_header('Content-Type', 'application/json')
                self.end_headers()
                self.wfile.write(b'{"error":"Empty body"}')
                return
            
            body = self.rfile.read(content_length)
            event = json.loads(body.decode('utf-8'))
            
            logger.info(f"Received event: {event}")
            
            # Enqueue the event for processing
            event_queue.put(event)
            
            # Send success response
            self.send_response(200)
            self.send_header('Content-Type', 'application/json')
            self.end_headers()
            response = {'status': 'received', 'event_id': event.get('id', 'unknown')}
            self.wfile.write(json.dumps(response).encode())
            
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
        """Suppress default logging - we use logger in handlers"""
        pass

def event_processor():
    """Process events from the queue and send to SQS"""
    while True:
        try:
            event = event_queue.get(timeout=30)
            
            # Add metadata
            event_with_metadata = {
                'received_at': datetime.now().isoformat(),
                'source': 'event-listener',
                'event': event
            }
            
            # Send to SQS
            response = get_sqs_client().send_message(
                QueueUrl=QUEUE_URL,
                MessageBody=json.dumps(event_with_metadata)
            )
            
            logger.info(f"Event sent to SQS: {response['MessageId']}")
            
        except queue.Empty:
            # Timeout - check connection
            logger.debug("No events in queue, checking connection...")
            continue
        except Exception as e:
            logger.error(f"Error sending to SQS: {str(e)}")
            # Don't requeue - let it fail and alert
            # Reduced sleep to prevent blocking
            time.sleep(1)

def main():
    """Main function"""
    logger.info("Starting SOAR Event Listener")
    logger.info(f"Queue URL: {QUEUE_URL}")
    logger.info(f"Port: {PORT}")
    
    try:
        # Create threaded server to handle concurrent requests
        server = ThreadingHTTPServer(('0.0.0.0', PORT), EventListenerHandler)
        logger.info(f"[OK] HTTP server created on port {PORT}")
        
        # Start event processor thread BEFORE serving (non-blocking)
        if QUEUE_URL:
            logger.info("Starting event processor thread...")
            processor_thread = threading.Thread(target=event_processor, daemon=True)
            processor_thread.start()
            logger.info("[OK] Event processor thread started")
        else:
            logger.warning("QUEUE_URL not set - events won't be processed")
        
        logger.info(f"[OK] Starting server - listening for requests...")
        server.serve_forever()
        
    except Exception as e:
        logger.error(f"FATAL ERROR: {e}")
        import traceback
        logger.error(traceback.format_exc())
        sys.exit(1)

if __name__ == '__main__':
    main()
