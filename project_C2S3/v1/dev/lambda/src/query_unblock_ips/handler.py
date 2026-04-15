"""
Query and Unblock IPs Lambda Handler
Runs every 30 minutes to query expired blocked IPs and remove them from security groups
"""

import json
import logging
import os
from datetime import datetime
import boto3
import psycopg2
import psycopg2.extras
from botocore.exceptions import ClientError

# Initialize AWS clients
ec2_client = boto3.client('ec2')
secretsmanager_client = boto3.client('secretsmanager')

# Configure logging
log_level = os.environ.get('LOG_LEVEL', 'INFO')
logger = logging.getLogger()
logger.setLevel(log_level)

# Environment variables
DATABASE_HOST = os.environ.get('DATABASE_HOST')
DB_NAME = os.environ.get('DB_NAME')
SECRETS_ARN = os.environ.get('SECRETS_ARN')
GRAFANA_SECURITY_GROUP_ID = os.environ.get('GRAFANA_SECURITY_GROUP_ID')


def get_db_credentials():
    """Retrieve database credentials from AWS Secrets Manager"""
    try:
        response = secretsmanager_client.get_secret_value(SecretId=SECRETS_ARN)
        secret = json.loads(response['SecretString'])
        return {
            'host': DATABASE_HOST,
            'user': secret.get('username'),
            'password': secret.get('password'),
            'database': DB_NAME,
            'port': 5432
        }
    except ClientError as e:
        logger.error(f"Error retrieving database credentials: {str(e)}")
        raise


def get_expired_blocked_ips():
    """Query database for IPs that have passed their expiration time"""
    try:
        creds = get_db_credentials()
        conn = psycopg2.connect(**creds)
        cursor = conn.cursor(cursor_factory=psycopg2.extras.DictCursor)
        
        query = """
        SELECT id, ip_address, service, reason, blocked_at, unblock_at, status
        FROM blocked_ips
        WHERE status = 'active' AND unblock_at <= CURRENT_TIMESTAMP
        ORDER BY unblock_at ASC
        """
        
        cursor.execute(query)
        expired_ips = cursor.fetchall()
        
        cursor.close()
        conn.close()
        
        logger.info(f"Found {len(expired_ips)} expired IP blocks to process")
        return expired_ips
    
    except psycopg2.Error as e:
        logger.error(f"Database error querying expired IPs: {str(e)}")
        return []


def revoke_security_group_rules(ip_address):
    """
    Revoke the DENY rule for an IP from the Grafana security group
    This allows the IP to access Grafana again
    """
    try:
        if not GRAFANA_SECURITY_GROUP_ID:
            logger.warning("GRAFANA_SECURITY_GROUP_ID not set, skipping security group update")
            return False
        
        # Get current security group rules to find the DENY rule
        sg_response = ec2_client.describe_security_groups(
            GroupIds=[GRAFANA_SECURITY_GROUP_ID]
        )
        
        sg_rules = sg_response['SecurityGroups'][0]
        revoked_rules = 0
        
        # Look for egress DENY rules targeting this IP
        for rule in sg_rules.get('IpPermissions', []):
            for ip_range in rule.get('IpRanges', []):
                if ip_range.get('CidrIp') == f"{ip_address}/32":
                    try:
                        ec2_client.revoke_security_group_ingress(
                            GroupId=GRAFANA_SECURITY_GROUP_ID,
                            IpPermissions=[rule]
                        )
                        revoked_rules += 1
                        logger.info(f"Revoked ingress rule for {ip_address} from {GRAFANA_SECURITY_GROUP_ID}")
                    except ClientError as e:
                        if 'InvalidPermission.NotFound' in str(e):
                            logger.info(f"Rule for {ip_address} already revoked")
                        else:
                            logger.error(f"Error revoking rule for {ip_address}: {str(e)}")
        
        # Look for IPv6 rules
        for rule in sg_rules.get('IpPermissions', []):
            for ip_range in rule.get('Ipv6Ranges', []):
                if ip_range.get('CidrIpv6') == f"{ip_address}/128":
                    try:
                        ec2_client.revoke_security_group_ingress(
                            GroupId=GRAFANA_SECURITY_GROUP_ID,
                            IpPermissions=[rule]
                        )
                        revoked_rules += 1
                        logger.info(f"Revoked IPv6 ingress rule for {ip_address}")
                    except ClientError as e:
                        if 'InvalidPermission.NotFound' in str(e):
                            logger.info(f"IPv6 rule for {ip_address} already revoked")
                        else:
                            logger.error(f"Error revoking IPv6 rule: {str(e)}")
        
        return revoked_rules > 0
    
    except ClientError as e:
        logger.error(f"Error managing security group rules for {ip_address}: {str(e)}")
        return False


def mark_ip_as_expired(ip_id, ip_address):
    """Update the status of an IP block to 'expired' in the database"""
    try:
        creds = get_db_credentials()
        conn = psycopg2.connect(**creds)
        cursor = conn.cursor()
        
        query = """
        UPDATE blocked_ips
        SET status = 'expired', updated_at = CURRENT_TIMESTAMP
        WHERE id = %s
        """
        
        cursor.execute(query, (ip_id,))
        conn.commit()
        
        cursor.close()
        conn.close()
        
        logger.info(f"Marked IP {ip_address} (ID: {ip_id}) as expired in database")
        return True
    
    except psycopg2.Error as e:
        logger.error(f"Database error marking IP as expired: {str(e)}")
        return False


def process_expired_ips(expired_ips):
    """
    Process list of expired IPs: revoke security group rules and update database
    """
    unblocked_count = 0
    failed_count = 0
    
    for ip_record in expired_ips:
        ip_address = ip_record['ip_address']
        ip_id = ip_record['id']
        
        logger.info(f"Processing expiration for IP {ip_address} (blocked at {ip_record['blocked_at']})")
        
        # Revoke security group rules
        sg_updated = revoke_security_group_rules(ip_address)
        
        # Mark as expired in database
        db_updated = mark_ip_as_expired(ip_id, ip_address)
        
        if sg_updated and db_updated:
            unblocked_count += 1
            logger.info(f"✓ Successfully unblocked IP {ip_address}")
        else:
            failed_count += 1
            logger.warning(f"✗ Partial/failed unblock for IP {ip_address} (SG: {sg_updated}, DB: {db_updated})")
    
    return {
        'unblocked_count': unblocked_count,
        'failed_count': failed_count,
        'total_processed': len(expired_ips)
    }


def lambda_handler(event, context):
    """
    Main Lambda handler
    Triggered by CloudWatch Events every 30 minutes
    """
    logger.info("=" * 80)
    logger.info("Query and Unblock IPs Lambda triggered")
    logger.info(f"Timestamp: {datetime.utcnow().isoformat()}")
    logger.info("=" * 80)
    
    try:
        # Query expired blocked IPs
        expired_ips = get_expired_blocked_ips()
        
        if not expired_ips:
            logger.info("No expired IP blocks found")
            return {
                'statusCode': 200,
                'body': json.dumps({
                    'message': 'No expired IPs to process',
                    'timestamp': datetime.utcnow().isoformat(),
                    'processed': 0,
                    'unblocked': 0,
                    'failed': 0
                })
            }
        
        # Process expired IPs
        results = process_expired_ips(expired_ips)
        
        logger.info(f"Query and Unblock summary:")
        logger.info(f"  - Total processed: {results['total_processed']}")
        logger.info(f"  - Successfully unblocked: {results['unblocked_count']}")
        logger.info(f"  - Failed: {results['failed_count']}")
        
        return {
            'statusCode': 200,
            'body': json.dumps({
                'message': 'Query and unblock operation completed',
                'timestamp': datetime.utcnow().isoformat(),
                'processed': results['total_processed'],
                'unblocked': results['unblocked_count'],
                'failed': results['failed_count']
            })
        }
    
    except Exception as e:
        logger.error(f"Unexpected error in lambda_handler: {str(e)}", exc_info=True)
        return {
            'statusCode': 500,
            'body': json.dumps({
                'error': 'Query and unblock operation failed',
                'message': str(e),
                'timestamp': datetime.utcnow().isoformat()
            })
        }
