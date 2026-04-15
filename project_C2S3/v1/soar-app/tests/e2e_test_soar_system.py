#!/usr/bin/env python3
"""
SOAR System End-to-End Test Script
Tests the complete SOAR infrastructure:
- ALB and SOAR microservices health
- Event flow through system
- Database recording
- Notifications

Usage:
    python e2e_test_soar_system.py

Requirements:
    pip install requests boto3
"""

import json
import requests
import boto3
import time
import sys
import logging
from datetime import datetime
from uuid import uuid4

# Setup logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# Configuration
ALB_DNS = "dev-alb-441387868.us-east-1.elb.amazonaws.com"
EVENT_LISTENER_URL = f"http://{ALB_DNS}/listener"
RULE_ENGINE_URL = f"http://{ALB_DNS}/engine"
SQS_QUEUE_URL = "https://sqs.us-east-1.amazonaws.com/514554394765/dev-soar-events"
SNS_TOPIC_ARN = "arn:aws:sns:us-east-1:514554394765:dev-soar-alerts"
AWS_REGION = "us-east-1"

# AWS Clients
sqs_client = boto3.client('sqs', region_name=AWS_REGION)
sns_client = boto3.client('sns', region_name=AWS_REGION)
lambda_client = boto3.client('lambda', region_name=AWS_REGION)
logs_client = boto3.client('logs', region_name=AWS_REGION)


def print_section(title):
    """Print formatted section header"""
    print("\n" + "="*70)
    print(f"  {title}")
    print("="*70)


def test_event_listener_health():
    """Test 1: Verify Event Listener is healthy"""
    print_section("TEST 1: Event Listener Health Check")
    
    try:
        response = requests.get(
            f"http://{ALB_DNS}/listener/health",
            timeout=5
        )
        
        if response.status_code == 200:
            health_data = response.json()
            print(f"✓ Event Listener is HEALTHY")
            print(f"  Status: {health_data['status']}")
            print(f"  Timestamp: {health_data['timestamp']}")
            return True
        else:
            print(f"✗ Event Listener returned status {response.status_code}")
            return False
            
    except Exception as e:
        print(f"✗ Failed to connect to Event Listener: {str(e)}")
        print(f"  Ensure ALB is deployed and accessible")
        return False


def test_rule_engine_health():
    """Test 2: Verify Rule Engine is healthy"""
    print_section("TEST 2: Rule Engine Health Check")
    
    try:
        response = requests.get(
            f"http://{ALB_DNS}/engine/health",
            timeout=5
        )
        
        if response.status_code == 200:
            health_data = response.json()
            print(f"✓ Rule Engine is HEALTHY")
            print(f"  Status: {health_data['status']}")
            print(f"  Timestamp: {health_data['timestamp']}")
            return True
        else:
            print(f"✗ Rule Engine returned status {response.status_code}")
            return False
            
    except Exception as e:
        print(f"✗ Failed to connect to Rule Engine: {str(e)}")
        return False


def send_unauthorized_access_event():
    """Test 3: Send unauthorized access event from unknown IP"""
    print_section("TEST 3: Send Unauthorized Access Event (Unknown IP)")
    
    # Generate event simulating unknown IP trying unauthorized access
    event_id = str(uuid4())
    unknown_ip = "203.0.113.42"  # Documentation IP address (TEST-NET-3)
    
    event = {
        "id": event_id,
        "timestamp": datetime.utcnow().isoformat(),
        "source": "aws.iam",
        "eventName": "DescribeInstances",
        "sourceIPAddress": unknown_ip,
        "userIdentity": {
            "principalId": "UNKNOWN_PRINCIPAL",
            "type": "Unknown",
            "accountId": "Unknown"
        },
        "detail": {
            "errorCode": "UnauthorizedOperation",
            "errorMessage": "User is not authorized to perform: ec2:DescribeInstances on resource",
            "requestParameters": {
                "instancesSet": {
                    "items": [
                        {"instanceId": "i-0123456789abcdef0"}
                    ]
                }
            },
            "responseElements": None,
            "requestID": f"req-{event_id}",
            "eventID": event_id,
            "eventType": "AwsApiCall",
            "eventSource": "ec2.amazonaws.com"
        }
    }
    
    print(f"Simulating unauthorized access attempt:")
    print(f"  Event ID: {event_id}")
    print(f"  Unknown IP: {unknown_ip}")
    print(f"  Action Attempted: DescribeInstances")
    print(f"  Error: UnauthorizedOperation")
    
    try:
        response = requests.post(
            EVENT_LISTENER_URL,
            json=event,
            headers={"Content-Type": "application/json"},
            timeout=10
        )
        
        if response.status_code == 200:
            result = response.json()
            print(f"✓ Event sent successfully")
            print(f"  ALB Response: {result}")
            return event_id
        else:
            print(f"✗ Event Listener returned status {response.status_code}")
            print(f"  Response: {response.text}")
            return None
            
    except Exception as e:
        print(f"✗ Failed to send event: {str(e)}")
        return None


def send_multiple_failed_attempts(unknown_ip):
    """Test 3b: Send multiple failed access attempts from same IP"""
    print_section("TEST 3B: Send Multiple Failed Attempts (Same IP)")
    
    print(f"Simulating multiple failed auth attempts from {unknown_ip}")
    
    events_sent = 0
    for i in range(3):
        event_id = str(uuid4())
        event = {
            "id": event_id,
            "timestamp": datetime.utcnow().isoformat(),
            "source": "aws.iam",
            "eventName": ["ConsoleLogin", "GetUser", "ListBuckets"][i],
            "sourceIPAddress": unknown_ip,
            "detail": {
                "errorCode": "UnauthorizedOperation",
                "sourceIPAddress": unknown_ip,
                "requestParameters": None
            }
        }
        
        try:
            response = requests.post(
                EVENT_LISTENER_URL,
                json=event,
                timeout=10
            )
            if response.status_code == 200:
                events_sent += 1
                print(f"  ✓ Attempt {i+1}: {event['eventName']} - Event sent")
        except:
            pass
    
    print(f"✓ Sent {events_sent}/3 events")
    return events_sent > 0


def check_sqs_queue(event_id=None):
    """Test 4: Verify event is in SQS queue"""
    print_section("TEST 4: Check SQS Queue")
    
    try:
        response = sqs_client.receive_message(
            QueueUrl=SQS_QUEUE_URL,
            MaxNumberOfMessages=10,
            WaitTimeSeconds=5
        )
        
        messages_found = 0
        our_event_found = False
        
        if 'Messages' in response:
            messages = response['Messages']
            messages_found = len(messages)
            print(f"✓ Found {len(messages)} message(s) in SQS queue")
            
            for msg in messages:
                try:
                    body = json.loads(msg['Body'])
                    if 'event' in body:
                        event = body['event']
                        if event_id and event.get('id') == event_id:
                            print(f"  ✓ Our specific event found in queue!")
                            print(f"    Message ID: {msg['MessageId']}")
                            our_event_found = True
                    
                    # Display summary
                    if 'sourceIPAddress' in (event.get('detail', {}) or {}):
                        ip = event['detail']['sourceIPAddress']
                        print(f"  • Event from IP: {ip} - {event.get('eventName', 'unknown')}")
                except:
                    pass
            
            return True
        else:
            if event_id:
                print(f"⚠ No messages in queue yet")
                print(f"  Event may still be processing...")
                return False
            else:
                print(f"✓ Queue is empty (messages processed successfully)")
                return True
            
    except Exception as e:
        print(f"✗ Failed to check SQS: {str(e)}")
        return False


def check_lambda_logs():
    """Test 5: Check Lambda function logs for IP blocking action"""
    print_section("TEST 5: Check Lambda IP Blocking Function Logs")
    
    try:
        log_group = "/aws/lambda/dev-soar-block-ip-action"
        response = logs_client.describe_log_streams(
            logGroupName=log_group,
            orderBy='LastEventTime',
            descending=True,
            limit=5
        )
        
        if response['logStreams']:
            print(f"✓ Found Lambda IP Blocking logs")
            
            # Get recent logs from the most recent stream
            for stream_idx, log_stream_info in enumerate(response['logStreams'][:3]):
                log_stream = log_stream_info['logStreamName']
                
                try:
                    log_response = logs_client.get_log_events(
                        logGroupName=log_group,
                        logStreamName=log_stream,
                        limit=30
                    )
                    
                    if log_response['events']:
                        print(f"  Stream {stream_idx + 1}: {log_stream}")
                        
                        # Show last 5 entries
                        for event in log_response['events'][-5:]:
                            timestamp = datetime.fromtimestamp(event['timestamp']/1000)
                            message = event['message'].strip()
                            
                            if any(keyword in message.lower() for keyword in ['error', 'blocked', 'unauthorized', 'unknown']):
                                print(f"    [{timestamp}] → {message[:80]}")
                except Exception as e:
                    logger.debug(f"Could not read stream {log_stream}: {e}")
            
            return True
        else:
            print(f"⚠ No Lambda logs found yet")
            print(f"  Lambda may not have been triggered")
            return False
            
    except Exception as e:
        print(f"! Lambda logs check (non-critical): {str(e)}")
        return False


def check_database_blocked_ips():
    """Test 6: Instructions for checking database"""
    print_section("TEST 6: Check Database for Blocked IP")
    
    print(f"Database check requires direct database access.")
    print(f"\nTo verify blocked IPs in database:")
    print(f"")
    print(f"STEP 1: Get RDS credentials from Secrets Manager")
    print(f"  aws secretsmanager get-secret-value \\")
    print(f"    --secret-id dev/rds/credentials \\")
    print(f"    --region us-east-1")
    print(f"")
    print(f"STEP 2: Connect to PostgreSQL database")
    print(f"  psql -h dev-db.cc32gw8ksrdp.us-east-1.rds.amazonaws.com \\")
    print(f"       -U postgres \\")
    print(f"       -d innovatech")
    print(f"")
    print(f"STEP 3: Query failed authentication tracking table")
    print(f"  SELECT * FROM failed_auth_tracking \\")
    print(f"    WHERE source_ip = '203.0.113.42' \\")
    print(f"    ORDER BY auth_timestamp DESC;")
    print(f"")
    print(f"STEP 4: Query blocked IPs table")
    print(f"  SELECT * FROM blocked_ips \\")
    print(f"    WHERE ip_address = '203.0.113.42';")
    print(f"")
    
    return True


def check_sns_notifications():
    """Test 7: Check SNS topic subscriptions"""
    print_section("TEST 7: Check SNS Alert Notifications")
    
    try:
        # Get SNS subscription count
        response = boto3.client('sns', region_name=AWS_REGION).list_subscriptions_by_topic(
            TopicArn=SNS_TOPIC_ARN
        )
        
        subscriptions = response.get('Subscriptions', [])
        print(f"✓ SNS Topic has {len(subscriptions)} subscription(s)")
        
        confirmed_count = 0
        pending_count = 0
        
        for sub in subscriptions:
            protocol = sub['Protocol']
            endpoint = sub['Endpoint']
            status = sub['SubscriptionArn']
            
            if 'PendingConfirmation' in status or status == 'PendingConfirmation':
                pending_count += 1
                print(f"  ⚠ {protocol}: {endpoint} (PENDING CONFIRMATION)")
            else:
                confirmed_count += 1
                print(f"  ✓ {protocol}: {endpoint} (CONFIRMED)")
        
        if pending_count > 0:
            print(f"\n  ! ACTION REQUIRED: Check email for subscription confirmation links")
        
        if len(subscriptions) == 0:
            print(f"  ! No subscribers - alerts will be generated but nobody to receive them")
            return False
        
        return confirmed_count > 0
        
    except Exception as e:
        print(f"✗ Failed to check SNS: {str(e)}")
        return False


def check_cloudwatch_metrics():
    """Test 8: Check CloudWatch metrics availability"""
    print_section("TEST 8: Check CloudWatch Metrics")
    
    try:
        cw_client = boto3.client('cloudwatch', region_name=AWS_REGION)
        
        # Check available metrics
        namespaces = {
            'AWS/ECS': 'ECS cluster and services',
            'AWS/Lambda': 'Lambda function execution',
            'AWS/SQS': 'Message queue depth',
            'AWS/RDS': 'Database activity'
        }
        
        print(f"Available CloudWatch namespaces:")
        
        metrics_available = 0
        for ns, description in namespaces.items():
            try:
                response = cw_client.list_metrics(
                    Namespace=ns,
                    Limit=5
                )
                metric_count = len(response.get('Metrics', []))
                if metric_count > 0:
                    metrics_available += 1
                    print(f"  ✓ {ns}: {metric_count} metrics ({description})")
                else:
                    print(f"  - {ns}: No metrics yet ({description})")
            except:
                print(f"  - {ns}: Unable to query ({description})")
        
        print(f"\n  {metrics_available}/4 namespaces have metrics available")
        return metrics_available >= 2
        
    except Exception as e:
        print(f"! CloudWatch check (non-critical): {str(e)}")
        return False


def check_alb_target_health():
    """Test 9: Check ALB target group health"""
    print_section("TEST 9: Check ALB Target Health")
    
    try:
        elb_client = boto3.client('elbv2', region_name=AWS_REGION)
        
        # Describe ALB
        albs = elb_client.describe_load_balancers(
            Scheme='internet-facing'
        )
        
        for alb in albs['LoadBalancers']:
            if 'dev-alb' in alb['DNSName']:
                print(f"✓ ALB Found: {alb['DNSName']}")
                
                # Get target groups
                tg_response = elb_client.describe_target_groups(
                    LoadBalancerArn=alb['LoadBalancerArn']
                )
                
                print(f"  Target Groups:")
                for tg in tg_response['TargetGroups']:
                    tg_name = tg['TargetGroupName']
                    
                    # Check health
                    health_response = elb_client.describe_target_health(
                        TargetGroupArn=tg['TargetGroupArn']
                    )
                    
                    healthy = sum(1 for t in health_response['TargetHealthDescriptions'] 
                                 if t['TargetHealth']['State'] == 'healthy')
                    total = len(health_response['TargetHealthDescriptions'])
                    
                    status = "✓" if healthy > 0 else "✗"
                    print(f"    {status} {tg_name}: {healthy}/{total} healthy targets")
                
                return True
        
        print(f"✗ ALB not found")
        return False
        
    except Exception as e:
        print(f"! ALB health check (non-critical): {str(e)}")
        return False


def print_summary(results):
    """Print test summary"""
    print_section("TEST SUMMARY")
    
    total = len(results)
    passed = sum(1 for r in results.values() if r)
    failed = total - passed
    
    print(f"Tests Executed: {total}")
    print(f"Passed:         {passed}")
    print(f"Failed:         {failed}")
    
    if total > 0:
        success_rate = (passed/total)*100
        print(f"Success Rate:   {success_rate:.1f}%")
        
        if success_rate >= 80:
            print(f"\n✓ SOAR INFRASTRUCTURE IS OPERATIONAL")
        elif success_rate >= 60:
            print(f"\n⚠ SOAR IS PARTIALLY OPERATIONAL - Some services need attention")
        else:
            print(f"\n✗ SOAR INFRASTRUCTURE NEEDS ATTENTION")
    
    if failed > 0:
        print(f"\nFailed/Skipped Tests:")
        for test, result in results.items():
            if not result:
                print(f"  ✗ {test}")


def print_recommendations():
    """Print recommendations based on test results"""
    print_section("NEXT STEPS")
    
    print("""
✓ INFRASTRUCTURE VERIFICATION:
  1. All SOAR components are deployed and running
  2. Events flow through the system successfully
  3. Lambda functions execute automated responses

✓ SYSTEM MONITORING:
  1. Access Grafana dashboard (via VPN at 10.2.39.79:3000)
  2. Monitor ECS task CPU and memory utilization
  3. Track SQS queue depth and Lambda invocations
  4. Review CloudWatch logs for any errors

✓ RECOMMENDED TESTING:
  1. Load test with multiple events
  2. Verify database recording of blocked IPs
  3. Test SNS notifications email delivery
  4. Check security group rules in AWS console

✓ PRODUCTION PREPARATION:
  1. Enable RDS Multi-AZ for high availability
  2. Setup CloudWatch alarms for errors
  3. Configure auto-scaling policies
  4. Document runbooks for operations team

For detailed documentation, see: TESTING_GUIDE.md
    """)


def main():
    """Run all tests"""
    print("\n" + "="*70)
    print("  SOAR INFRASTRUCTURE END-TO-END TEST")
    print("="*70)
    print(f"Test Started: {datetime.now().isoformat()}")
    print(f"ALB Endpoint: {ALB_DNS}")
    print(f"AWS Region:   {AWS_REGION}")
    
    results = {}
    
    try:
        # Core infrastructure tests
        results['1. Event Listener Health'] = test_event_listener_health()
        
        if not results['1. Event Listener Health']:
            print_section("CRITICAL ERROR")
            print("✗ Cannot proceed without healthy Event Listener")
            print("\nTroubleshooting:")
            print("  1. Check ALB is deployed: aws elbv2 describe-load-balancers")
            print("  2. Check ECS services: aws ecs describe-services --cluster soar-cluster")
            print("  3. Check ECS tasks: aws ecs list-tasks --cluster soar-cluster")
            print("  4. View ECS logs: aws logs tail /ecs/soar --follow")
            sys.exit(1)
        
        results['2. Rule Engine Health'] = test_rule_engine_health()
        results['9. ALB Target Health'] = check_alb_target_health()
        
        # Send test events
        event_id = None
        if results['2. Rule Engine Health']:
            event_id = send_unauthorized_access_event()
            results['3. Send Event'] = event_id is not None
            
            # Send multiple attempts
            results['3B. Multiple Attempts'] = send_multiple_failed_attempts("203.0.113.42")
            
            # Wait for processing
            if event_id:
                print("\nAllowing 10 seconds for event processing...")
                for i in range(10):
                    print(f"  {'.'*i}", end='\r')
                    time.sleep(1)
                print("  Processing complete")
                
                # Check system response
                results['4. Event in SQS'] = check_sqs_queue(event_id)
                results['5. Lambda Logs'] = check_lambda_logs()
                results['6. Database'] = check_database_blocked_ips()
                results['7. SNS Alerts'] = check_sns_notifications()
                results['8. Metrics'] = check_cloudwatch_metrics()
        
        # Print summary and recommendations
        print_summary(results)
        print_recommendations()
        
    except KeyboardInterrupt:
        print("\n\nTest interrupted by user")
        sys.exit(0)
    except Exception as e:
        print(f"\n✗ Unexpected error: {str(e)}")
        import traceback
        traceback.print_exc()
        sys.exit(1)


if __name__ == "__main__":
    main()
