#!/usr/bin/env python3
"""
Auto-Unblock Lambda for SOAR
Runs periodically (via CloudWatch Events) to invoke block_ip_action Lambda with check_expiry action
"""

import json
import logging
import os
import boto3
from datetime import datetime

logger = logging.getLogger()
logger.setLevel(os.getenv('LOG_LEVEL', 'INFO'))

lambda_client = boto3.client('lambda')


def lambda_handler(event, context):
    """
    Periodically invoke block_ip_action Lambda to check for expired IP blocks.
    This Lambda should be invoked by CloudWatch Events (recommended: every 30 minutes).
    """
    try:
        logger.info("Starting auto-unblock check")
        
        # Invoke the block_ip_action Lambda with check_expiry action
        response = lambda_client.invoke(
            FunctionName=f"{os.getenv('ENVIRONMENT', 'dev')}-soar-block-ip-action",
            InvocationType='RequestResponse',
            Payload=json.dumps({
                'action': 'check_expiry'
            })
        )
        
        response_payload = json.loads(response['Payload'].read())
        logger.info(f"Block IP action response: {response_payload}")
        
        return {
            'statusCode': 200,
            'body': json.dumps({
                'message': 'Auto-unblock check completed',
                'timestamp': datetime.now().isoformat(),
                'lambda_response': response_payload
            })
        }
    
    except Exception as e:
        logger.error(f"Error in auto-unblock: {str(e)}", exc_info=True)
        return {
            'statusCode': 500,
            'body': json.dumps({
                'error': str(e),
                'timestamp': datetime.now().isoformat()
            })
        }
