#!/usr/bin/env python3
"""
IP Blocking Rule Engine for SOAR
Monitors failed auth attempts and automatically blocks IPs after threshold is reached
"""

import json
import logging
import os
from datetime import datetime, timedelta
import psycopg2
from psycopg2.extras import RealDictCursor
import boto3

logger = logging.getLogger(__name__)
logger.setLevel(os.getenv('LOG_LEVEL', 'INFO'))

# Configuration
FAILURE_THRESHOLD = 5  # Block after 5 failures
TRACKING_WINDOW_HOURS = 1  # Count failures in last 1 hour
AUTO_UNBLOCK_HOURS = 3  # Auto-unblock after 3 hours
LAMBDA_ARN = os.getenv('BLOCK_IP_LAMBDA_ARN')

lambda_client = boto3.client('lambda')


class IPBlockingRuleEngine:
    """Rule engine for automatic IP blocking based on failed auth attempts"""
    
    def __init__(self, db_host, db_name, db_user, db_password):
        self.db_host = db_host.split(':')[0]  # Extract host from endpoint
        self.db_name = db_name
        self.db_user = db_user
        self.db_password = db_password
    
    def get_connection(self):
        """Get database connection"""
        return psycopg2.connect(
            host=self.db_host,
            database=self.db_name,
            user=self.db_user,
            password=self.db_password,
            cursor_factory=RealDictCursor
        )
    
    def count_recent_failures(self, ip_address, service='grafana'):
        """Count failed auth attempts for an IP in the last hour"""
        try:
            conn = self.get_connection()
            cursor = conn.cursor()
            
            cutoff_time = datetime.now() - timedelta(hours=TRACKING_WINDOW_HOURS)
            
            query = """
                SELECT COUNT(*) as failure_count
                FROM failed_auth_attempts
                WHERE ip_address = %s
                  AND service = %s
                  AND attempt_timestamp > %s
            """
            
            cursor.execute(query, (ip_address, service, cutoff_time))
            result = cursor.fetchone()
            cursor.close()
            conn.close()
            
            return result['failure_count'] if result else 0
        except Exception as e:
            logger.error(f"Error counting failures: {str(e)}")
            raise
    
    def record_failed_attempt(self, ip_address, username, service='grafana', reason='authentication_failed'):
        """Record a failed auth attempt in database"""
        try:
            conn = self.get_connection()
            cursor = conn.cursor()
            
            query = """
                INSERT INTO failed_auth_attempts 
                (ip_address, service, username, reason, attempt_timestamp)
                VALUES (%s, %s, %s, %s, %s)
            """
            
            cursor.execute(query, (ip_address, service, username, reason, datetime.now()))
            conn.commit()
            cursor.close()
            conn.close()
            
            logger.info(f"Recorded failed auth attempt from {ip_address}")
        except Exception as e:
            logger.error(f"Error recording failed attempt: {str(e)}")
            raise
    
    def is_already_blocked(self, ip_address, service='grafana'):
        """Check if IP is already blocked and active"""
        try:
            conn = self.get_connection()
            cursor = conn.cursor()
            
            query = """
                SELECT id, status, unblock_at
                FROM blocked_ips
                WHERE ip_address = %s AND service = %s
            """
            
            cursor.execute(query, (ip_address, service))
            result = cursor.fetchone()
            cursor.close()
            conn.close()
            
            if not result:
                return False
            
            # If unblock_at has passed, mark as expired and return False
            if result['unblock_at'] and result['unblock_at'] <= datetime.now():
                self.mark_expired(ip_address, service)
                return False
            
            return result['status'] == 'active'
        except Exception as e:
            logger.error(f"Error checking if IP is blocked: {str(e)}")
            return False
    
    def block_ip(self, ip_address, username, service='grafana', reason='Exceeded failed auth threshold'):
        """Block an IP by recording it in database and updating security group"""
        try:
            conn = self.get_connection()
            cursor = conn.cursor()
            
            unblock_at = datetime.now() + timedelta(hours=AUTO_UNBLOCK_HOURS)
            
            query = """
                INSERT INTO blocked_ips 
                (ip_address, service, reason, blocked_at, unblock_at, status)
                VALUES (%s, %s, %s, %s, %s, 'active')
                ON CONFLICT (ip_address) DO UPDATE 
                SET status = 'active', unblock_at = %s, updated_at = CURRENT_TIMESTAMP
            """
            
            cursor.execute(query, (ip_address, service, reason, datetime.now(), unblock_at, unblock_at))
            conn.commit()
            cursor.close()
            conn.close()
            
            logger.info(f"Blocked IP {ip_address} for service {service} until {unblock_at}")
            
            # Call Lambda to update security group
            self._invoke_block_lambda(ip_address, service, reason)
            
            return True
        except Exception as e:
            logger.error(f"Error blocking IP: {str(e)}")
            raise
    
    def mark_expired(self, ip_address, service='grafana'):
        """Mark a blocked IP as expired"""
        try:
            conn = self.get_connection()
            cursor = conn.cursor()
            
            query = """
                UPDATE blocked_ips
                SET status = 'expired', updated_at = CURRENT_TIMESTAMP
                WHERE ip_address = %s AND service = %s
            """
            
            cursor.execute(query, (ip_address, service))
            conn.commit()
            cursor.close()
            conn.close()
            
            logger.info(f"Marked IP {ip_address} as expired")
        except Exception as e:
            logger.error(f"Error marking IP as expired: {str(e)}")
    
    def _invoke_block_lambda(self, ip_address, service, reason):
        """Invoke Lambda to update security groups"""
        try:
            payload = {
                'action': 'block',
                'ip_address': ip_address,
                'service': service,
                'reason': reason
            }
            
            lambda_client.invoke(
                FunctionName=LAMBDA_ARN,
                InvocationType='Event',  # Async invocation
                Payload=json.dumps(payload)
            )
            
            logger.info(f"Invoked block Lambda for {ip_address}")
        except Exception as e:
            logger.error(f"Error invoking block Lambda: {str(e)}")
    
    def process_failed_auth_event(self, event):
        """Main entry point: process a failed auth event and decide if blocking is needed"""
        try:
            ip_address = event.get('ip_address')
            username = event.get('username', 'unknown')
            service = event.get('service', 'grafana')
            reason = event.get('reason', 'authentication_failed')
            
            if not ip_address:
                logger.warning("Received event without ip_address")
                return {'status': 'ignored', 'reason': 'no_ip_address'}
            
            # Record the failed attempt
            self.record_failed_attempt(ip_address, username, service, reason)
            
            # Check if already blocked
            if self.is_already_blocked(ip_address, service):
                logger.info(f"IP {ip_address} already blocked")
                return {'status': 'already_blocked'}
            
            # Count recent failures
            failure_count = self.count_recent_failures(ip_address, service)
            
            logger.info(f"IP {ip_address} has {failure_count} failures in last {TRACKING_WINDOW_HOURS} hour(s)")
            
            # Block if threshold reached
            if failure_count >= FAILURE_THRESHOLD:
                self.block_ip(ip_address, username, service, 
                            f"{failure_count} failed attempts in {TRACKING_WINDOW_HOURS} hour(s)")
                return {
                    'status': 'blocked',
                    'failures': failure_count,
                    'threshold': FAILURE_THRESHOLD,
                    'auto_unblock_hours': AUTO_UNBLOCK_HOURS
                }
            
            return {
                'status': 'recorded',
                'failures': failure_count,
                'threshold': FAILURE_THRESHOLD,
                'failures_until_block': FAILURE_THRESHOLD - failure_count
            }
        except Exception as e:
            logger.error(f"Error processing failed auth event: {str(e)}", exc_info=True)
            return {'status': 'error', 'message': str(e)}
