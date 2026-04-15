import json
import psycopg2
import boto3
import logging
import os
from datetime import datetime, timedelta
import base64
from ipaddress import ip_address

logger = logging.getLogger()
logger.setLevel(os.getenv('LOG_LEVEL', 'INFO'))

secrets_client = boto3.client('secretsmanager')
ec2_client = boto3.client('ec2')
sns_client = boto3.client('sns')

# Configuration
GRAFANA_SECURITY_GROUP_ID = os.getenv('GRAFANA_SECURITY_GROUP_ID')
IP_BLOCKING_SNS_TOPIC = os.getenv('IP_BLOCKING_SNS_TOPIC', 'arn:aws:sns:us-east-1:514554394765:dev-ip-blocking-events')


def get_db_credentials():
    """Retrieve database credentials from Secrets Manager"""
    try:
        secrets_arn = os.getenv('SECRETS_ARN')
        logger.info(f"Retrieving secrets from: {secrets_arn}")
        response = secrets_client.get_secret_value(SecretId=secrets_arn)
        
        if 'SecretString' in response:
            secret = json.loads(response['SecretString'])
        else:
            secret = json.loads(base64.b64decode(response['SecretBinary']))
        
        logger.info("âœ“ Successfully retrieved credentials from Secrets Manager")
        return secret
    except Exception as e:
        logger.error(f"Error retrieving secrets: {str(e)}", exc_info=True)
        raise


def remove_ip_from_nacl(ip_address_str):
    """Remove deny rule from Network ACL for unblocked IP"""
    try:
        if not GRAFANA_SECURITY_GROUP_ID:
            logger.warning("GRAFANA_SECURITY_GROUP_ID not set, skipping NACL removal")
            return False
            
        # Find all ENIs using this Security Group
        network_interfaces = ec2_client.describe_network_interfaces(
            Filters=[{'Name': 'group-id', 'Values': [GRAFANA_SECURITY_GROUP_ID]}]
        )
        
        if not network_interfaces.get('NetworkInterfaces'):
            logger.warning(f"No active ENIs found with SG {GRAFANA_SECURITY_GROUP_ID}")
            return False
            
        subnet_ids = list(set([eni['SubnetId'] for eni in network_interfaces['NetworkInterfaces']]))

        vpn_subnets = os.getenv('VPN_SUBNET_IDS', '')
        if vpn_subnets:
            subnet_ids.extend(vpn_subnets.split('|'))
            subnet_ids = list(set(subnet_ids))

        success = True

        for subnet_id in subnet_ids:
            entries = acls['NetworkAcls'][0]['Entries']
            
            # Find the rule number for this IP
            rule_number = None
            for entry in entries:
                if not entry['Egress'] and entry.get('CidrBlock') == f"{ip_address_str}/32" and entry.get('RuleAction') == 'deny':
                    rule_number = entry['RuleNumber']
                    break
            
            if rule_number is None:
                logger.info(f"IP {ip_address_str} not found in NACL {nacl_id}")
                continue
                
            # Delete the entry
            ec2_client.delete_network_acl_entry(
                NetworkAclId=nacl_id,
                RuleNumber=rule_number,
                Egress=False
            )
            logger.info(f"Successfully removed NACL deny rule {rule_number} for {ip_address_str} from {nacl_id}")
            
        return success
    
    except Exception as e:
        logger.error(f"Error removing from NACL: {str(e)}", exc_info=True)
        return False


def block_ip_in_nacl(ip_address_str, description="Blocked by SOAR IP blocking engine"):
    """Add deny rule to Network ACL associated with Grafana's subnet for blocked IP"""
    try:
        # Prevent blocking private IPs which could be the VPN NAT IP
        # try:
        #     ip_obj = ip_address(ip_address_str)
        #     if ip_obj.is_private:
        #         logger.warning(f"IP {ip_address_str} is a private IP. Blocking it might lock out the VPN Endpoint. Skipping NACL block.")
        #         return True
        # except ValueError:
        #     pass

        if not GRAFANA_SECURITY_GROUP_ID:
            logger.warning("GRAFANA_SECURITY_GROUP_ID not set, skipping NACL update")
            return False
            
        # 1. Find all ENIs using this Security Group
        network_interfaces = ec2_client.describe_network_interfaces(
            Filters=[{'Name': 'group-id', 'Values': [GRAFANA_SECURITY_GROUP_ID]}]
        )
        
        if not network_interfaces.get('NetworkInterfaces'):
            logger.warning(f"No active ENIs found with SG {GRAFANA_SECURITY_GROUP_ID}")
            return False
            
        # Get unique subnets used by these network interfaces
        subnet_ids = list(set([eni['SubnetId'] for eni in network_interfaces['NetworkInterfaces']]))
        
        vpn_subnets = os.getenv('VPN_SUBNET_IDS', '')
        if vpn_subnets:
            subnet_ids.extend(vpn_subnets.split('|'))
            subnet_ids = list(set(subnet_ids))

        for subnet_id in subnet_ids:
            logger.info(f"Finding NACL for subnet: {subnet_id}")
            acls = ec2_client.describe_network_acls(
                Filters=[{'Name': 'association.subnet-id', 'Values': [subnet_id]}]
            )
            
            if not acls.get('NetworkAcls'):
                logger.error(f"Could not find Network ACL for subnet {subnet_id}")
                success = False
                continue
                
            nacl_id = acls['NetworkAcls'][0]['NetworkAclId']
            logger.info(f"Found Network ACL: {nacl_id}")
            
            entries = acls['NetworkAcls'][0]['Entries']
            
            # Check if exactly this IP is already denied on ingress
            already_blocked = False
            for entry in entries:
                if not entry['Egress'] and entry.get('CidrBlock') == f"{ip_address_str}/32" and entry.get('RuleAction') == 'deny':
                    already_blocked = True
                    break
            
            if already_blocked:
                logger.info(f"IP {ip_address_str} is already blocked in NACL {nacl_id}")
                continue
                
            # Find next lowest available rule number (between 1 and 99 for priority DENY rules)
            existing_rule_numbers = [entry['RuleNumber'] for entry in entries if not entry['Egress']]
            next_rule_number = 1
            while next_rule_number in existing_rule_numbers:
                next_rule_number += 1
                
            if next_rule_number >= 100:
                logger.error(f"All INGRESS priority deny rule slots (1-99) used in NACL {nacl_id}")
                # Send SNS alert about quota
                try:
                    sns_client.publish(
                        TopicArn=IP_BLOCKING_SNS_TOPIC,
                        Subject='[SOAR CRITICAL] NACL Rule Quota Exceeded',
                        Message=f"NACL {nacl_id} has reached maximum rule capacity. Cannot block new IPs. Consider cleaning up expired rules."
                    )
                except Exception as sns_e:
                    logger.error(f"Failed to send quota alert: {str(sns_e)}")
                success = False
                continue
                
            # Create Deny entry with retry logic for race conditions
            max_retries = 3
            retry_count = 0
            while retry_count < max_retries:
                try:
                    ip_obj = ip_address(ip_address_str)
                    if ip_obj.version == 4:
                        ec2_client.create_network_acl_entry(
                            NetworkAclId=nacl_id,
                            RuleNumber=next_rule_number,
                            Protocol='-1',
                            RuleAction='deny',
                            Egress=False,
                            CidrBlock=f"{ip_address_str}/32"
                        )
                    else:
                        ec2_client.create_network_acl_entry(
                            NetworkAclId=nacl_id,
                            RuleNumber=next_rule_number,
                            Protocol='-1',
                            RuleAction='deny',
                            Egress=False,
                            Ipv6CidrBlock=f"{ip_address_str}/128"
                        )
                    logger.info(f"Successfully added NACL deny rule {next_rule_number} for {ip_address_str} to {nacl_id}")
                    break  # Success, exit retry loop
                except Exception as create_error:
                    if 'RuleNumberExists' in str(create_error) or 'NetworkAclEntryAlreadyExists' in str(create_error):
                        # Race condition - another Lambda used this rule number
                        retry_count += 1
                        logger.warning(f"Rule number {next_rule_number} already exists, retrying with next number (attempt {retry_count}/{max_retries})")
                        next_rule_number += 1
                        if next_rule_number >= 100:
                            logger.error(f"Exhausted rule numbers during retry")
                            success = False
                            break
                    else:
                        # Different error, don't retry
                        logger.error(f"Failed to create NACL entry: {str(create_error)}")
                        success = False
                        break
            
        return success
    
    except Exception as e:
        logger.error(f"Error updating NACL: {str(e)}", exc_info=True)
        return False


def block_ip_in_database(ip_address_str, reason, service='grafana'):
    """Log blocked IP to database with auto-unblock timestamp"""
    connection = None
    cursor = None
    try:
        logger.info(f"Starting database connection for IP: {ip_address_str}")
        credentials = get_db_credentials()
        
        db_host = os.getenv('DATABASE_HOST').split(':')[0]
        db_name = os.getenv('DB_NAME')
        logger.info(f"Connecting to {db_host}:{db_name}")
        
        connection = psycopg2.connect(
            host=db_host,
            database=db_name,
            user=credentials['username'],
            password=credentials['password'],
            connect_timeout=10
        )
        
        logger.info("âœ“ Database connection established")
        cursor = connection.cursor()
        cursor.execute("CREATE TABLE IF NOT EXISTS blocked_ips (id SERIAL PRIMARY KEY, ip_address INET NOT NULL UNIQUE, service VARCHAR(50) NOT NULL, reason TEXT, blocked_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, unblock_at TIMESTAMP, status VARCHAR(20) DEFAULT 'active', blocked_by VARCHAR(255) DEFAULT 'soar-rule-engine', created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);")
        connection.commit()
        
        # Insert blocked IP record with 5-hour auto-unblock time
        unblock_at = datetime.now() + timedelta(hours=5)
        
        
        insert_sql = """
        INSERT INTO blocked_ips 
        (ip_address, service, reason, blocked_at, unblock_at, status)
        VALUES (%s, %s, %s, %s, %s, 'active')
        ON CONFLICT (ip_address) DO UPDATE 
        SET status = 'active', unblock_at = %s, updated_at = CURRENT_TIMESTAMP
        """
        
        cursor.execute(insert_sql, (
            ip_address_str, 
            service, 
            reason, 
            datetime.now(), 
            unblock_at,
            unblock_at
        ))
        
        connection.commit()
        
        logger.info(f"IP {ip_address_str} blocked and logged for reason: {reason}, auto-unblock at {unblock_at}")
        return True
        
    except Exception as e:
        logger.error(f"Error blocking IP in database: {str(e)}", exc_info=True)
        raise
    finally:
        if cursor:
            cursor.close()
        if connection:
            connection.close()
        logger.info("Database connection closed")


def publish_blocking_notification(ip_address_str, reason, service='grafana', action='block'):
    """Publish IP blocking event to SNS for email notifications"""
    try:
        # Prepare SNS message with IP blocking details
        message_detail = {
            'action': action,
            'ip_address': ip_address_str,
            'service': service,
            'reason': reason,
            'timestamp': datetime.now().isoformat(),
            'source': 'soar-block-ip-action'
        }
        
        if action == 'block':
            message_detail['auto_unblock_hours'] = 5
            subject = f"[SOAR] IP BLOCKED - {ip_address_str}"
        else:
            subject = f"[SOAR] IP UNBLOCKED - {ip_address_str}"
        
        # Publish to SNS topic
        response = sns_client.publish(
            TopicArn=IP_BLOCKING_SNS_TOPIC,
            Subject=subject,
            Message=json.dumps(message_detail, indent=2)
        )
        
        logger.info(f"Published {action} notification to SNS: {response['MessageId']}")
        return True
        
    except Exception as e:
        logger.error(f"Error publishing SNS notification: {str(e)}")
        # Don't fail the blocking operation if SNS fails
        return False


def unblock_expired_ips():
    """Mark expired IPs as expired in database and remove from NACL"""
    connection = None
    cursor = None
    try:
        credentials = get_db_credentials()
        
        connection = psycopg2.connect(
            host=os.getenv('DATABASE_HOST').split(':')[0],
            database=os.getenv('DB_NAME'),
            user=credentials['username'],
            password=credentials['password']
        )
        
        cursor = connection.cursor()
        cursor.execute("CREATE TABLE IF NOT EXISTS blocked_ips (id SERIAL PRIMARY KEY, ip_address INET NOT NULL UNIQUE, service VARCHAR(50) NOT NULL, reason TEXT, blocked_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, unblock_at TIMESTAMP, status VARCHAR(20) DEFAULT 'active', blocked_by VARCHAR(255) DEFAULT 'soar-rule-engine', created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP, updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP);")
        connection.commit()
        
        # Find and update expired IPs
        update_sql = """
        UPDATE blocked_ips
        SET status = 'expired', updated_at = CURRENT_TIMESTAMP
        WHERE status = 'active' AND unblock_at IS NOT NULL AND unblock_at <= CURRENT_TIMESTAMP
        RETURNING ip_address
        """
        
        cursor.execute(update_sql)
        expired_ips = cursor.fetchall()
        connection.commit()
        
        if expired_ips:
            logger.info(f"Marked {len(expired_ips)} IPs as expired: {[ip[0] for ip in expired_ips]}")
            
            # Remove from NACL
            for ip_tuple in expired_ips:
                ip_str = str(ip_tuple[0])
                try:
                    remove_ip_from_nacl(ip_str)
                    logger.info(f"Removed {ip_str} from NACL")
                except Exception as e:
                    logger.error(f"Failed to remove {ip_str} from NACL: {str(e)}")
        
        return True
        
    except Exception as e:
        logger.error(f"Error updating expired IPs: {str(e)}", exc_info=True)
        return False
    finally:
        if cursor:
            cursor.close()
        if connection:
            connection.close()


def lambda_handler(event, context):
    """
    Lambda handler for Grafana IP blocking action.
    Blocks IPs at database and security group level.
    """
    try:
        logger.info(f"Received event: {json.dumps(event)}")
        
        # Handle direct invocation (from Rule Engine)
        if 'action' in event:
            action = event.get('action')
            
            if action == 'block':
                ip_address_str = event.get('ip_address')
                service = event.get('service', 'grafana')
                reason = event.get('reason', 'SOAR automatic blocking')
                
                if not ip_address_str:
                    return {'statusCode': 400, 'error': 'ip_address required'}
                
                # Validate IP address format
                try:
                    ip_obj = ip_address(ip_address_str)
                    # Determine if IPv4 or IPv6
                    if ip_obj.version == 4:
                        cidr_suffix = '/32'
                    else:
                        cidr_suffix = '/128'
                except ValueError:
                    return {'statusCode': 400, 'error': f'Invalid IP address: {ip_address_str}'}
                
                # Block in database
                block_ip_in_database(ip_address_str, reason, service)
                
                # Update security group
                block_ip_in_nacl(ip_address_str, reason)
                
                # Publish notification to SNS for email alerts
                publish_blocking_notification(ip_address_str, reason, service, 'block')
                
                return {
                    'statusCode': 200,
                    'body': json.dumps({
                        'message': 'IP blocked successfully',
                        'ip': ip_address_str,
                        'auto_unblock_hours': 5,
                        'notification': 'Email alert sent'
                    })
                }
            
            elif action == 'check_expiry':
                # Check for expired blocks and mark them
                unblock_expired_ips()
                return {
                    'statusCode': 200,
                    'body': json.dumps({'message': 'Expiry check completed'})
                }
        
        # Handle SQS records (legacy)
        blocked_ips = []
        for record in event.get('Records', []):
            message_body = json.loads(record['body'])
            detail = message_body.get('detail', {})
            source_ip = detail.get('sourceIPAddress')
            
            if source_ip:
                reason = f"Suspicious activity: {detail.get('eventName', 'Unknown')} (Error: {detail.get('errorCode', 'Unknown')})"
                block_ip_in_database(source_ip, reason)
                block_ip_in_nacl(source_ip, reason)
                publish_blocking_notification(source_ip, reason, 'grafana', 'block')
                blocked_ips.append({'ip': source_ip, 'timestamp': datetime.now().isoformat()})
        
        return {
            'statusCode': 200,
            'body': json.dumps({
                'message': 'IP blocking action completed',
                'blocked_count': len(blocked_ips)
            })
        }
        
    except Exception as e:
        logger.error(f"Error processing event: {str(e)}", exc_info=True)
        return {
            'statusCode': 500,
            'body': json.dumps({'error': str(e)})
        }
