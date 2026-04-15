import json
import boto3
import logging
import os
from datetime import datetime

sns_client = boto3.client('sns')
logger = logging.getLogger()
logger.setLevel(os.getenv('LOG_LEVEL', 'INFO'))

SNS_TOPIC_ARN = os.getenv('SNS_TOPIC_ARN')

def format_ip_blocking_email(detail):
    """Format email for IP blocking events"""
    ip_address = detail.get('ip_address', 'Unknown')
    reason = detail.get('reason', 'Failed authentication attempts')
    failure_count = detail.get('failure_count', 'N/A')
    service = detail.get('service', 'grafana')
    action_type = detail.get('action', 'block')
    
    if action_type == 'block':
        email_body = f"""
🚨 SECURITY ALERT - IP BLOCKED 🚨
=====================================

An IP address has been automatically blocked by the SOAR system.

BLOCKED IP:           {ip_address}
SERVICE:              {service}
REASON:               {reason}
ATTEMPTS DETECTED:    {failure_count}
TIMESTAMP:            {datetime.now().isoformat()}

ACTION TAKEN:
- IP has been added to blocked_ips table in database
- Security group rules have been updated
- Auto-unblock scheduled (default: 3 hours)
- Alert sent to security team

NEXT STEPS:
1. Review the blocking reason above
2. Check CloudWatch logs for detailed activity
3. Verify in AWS RDS database if needed
4. If this is a false positive, manually unblock via database

Commands to verify in database:
  SELECT * FROM blocked_ips WHERE ip_address = '{ip_address}';

---
This is an automated alert from the SOAR system.
Do not reply to this email.
"""
    else:  # unblock action
        email_body = f"""
✓ SECURITY ALERT - IP UNBLOCKED ✓
=====================================

An IP address has been automatically unblocked by the SOAR system.

UNBLOCKED IP:         {ip_address}
SERVICE:              {service}
TIMESTAMP:            {datetime.now().isoformat()}

The auto-unblock window has expired and this IP has been restored to normal status.

---
This is an automated alert from the SOAR system.
Do not reply to this email.
"""
    
    return email_body


def format_generic_email(event_type, source, detail):
    """Format generic email for other events"""
    email_body = f"""
Security Event Alert
====================
Type: {event_type}
Source: {source}
Timestamp: {datetime.now().isoformat()}

Details:
--------
{json.dumps(detail, indent=2)}

---
This is an automated alert from the SOAR system.
"""
    return email_body


def lambda_handler(event, context):
    """
    Lambda handler for email notification action.
    Receives security events from SQS and sends email notifications via SNS.
    """
    try:
        logger.info(f"Received event: {json.dumps(event)}")
        
        # Process SQS records
        for record in event.get('Records', []):
            message_body = json.loads(record['body'])
            
            # Extract relevant information from the event
            event_type = message_body.get('detail-type', 'Security Event')
            source = message_body.get('source', 'Unknown')
            detail = message_body.get('detail', {})
            
            # Format email based on event type
            if 'ip_address' in detail and source.lower() in ['soar', 'security']:
                # IP blocking/unblocking event
                subject = f"[SOAR] IP Blocking Alert - {detail.get('action', 'BLOCKED').upper()}"
                email_body = format_ip_blocking_email(detail)
            else:
                # Generic security event
                subject = f"[SOAR] Security Alert - {event_type}"
                email_body = format_generic_email(event_type, source, detail)
            
            # Publish to SNS
            response = sns_client.publish(
                TopicArn=SNS_TOPIC_ARN,
                Subject=subject,
                Message=email_body
            )
            
            logger.info(f"SNS notification sent: {response['MessageId']}")
            logger.info(f"Alert sent to: {SNS_TOPIC_ARN}")
        
        return {
            'statusCode': 200,
            'body': json.dumps({
                'message': 'Email notifications sent successfully',
                'records_processed': len(event.get('Records', []))
            })
        }
        
    except Exception as e:
        logger.error(f"Error processing event: {str(e)}", exc_info=True)
        raise
