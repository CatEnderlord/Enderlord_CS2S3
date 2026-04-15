#!/usr/bin/env python3
"""
Check CloudWatch logs for Lambda executions
"""

import boto3
import json
from datetime import datetime, timedelta, timezone

# AWS clients
logs_client = boto3.client('logs', region_name='us-east-1')

def check_lambda_logs(log_group, function_name):
    """Query CloudWatch logs for Lambda function"""
    print(f"\n{'='*70}")
    print(f"Checking logs for: {function_name}")
    print(f"Log group: {log_group}")
    print('='*70)
    
    try:
        # Get log streams (most recent first)
        streams_response = logs_client.describe_log_streams(
            logGroupName=log_group,
            orderBy='LastEventTime',
            descending=True,
            limit=10
        )
        
        if 'logStreams' not in streams_response or len(streams_response['logStreams']) == 0:
            print("❌ No log streams found")
            return
        
        print(f"✓ Found {len(streams_response['logStreams'])} log stream(s)\n")
        
        # Get events from each stream
        for i, stream in enumerate(streams_response['logStreams'], 1):
            stream_name = stream['logStreamName']
            print(f"\n📋 Stream {i}: {stream_name}")
            
            try:
                events_response = logs_client.get_log_events(
                    logGroupName=log_group,
                    logStreamName=stream_name,
                    limit=100
                )
                
                if 'events' not in events_response or len(events_response['events']) == 0:
                    print(f"   (no events)")
                    continue
                
                events = events_response['events']
                print(f"   Events: {len(events)}")
                print(f"   {'─'*66}")
                
                for event in events[-20:]:  # Show last 20 events
                    message = event['message'].strip()
                    timestamp = datetime.fromtimestamp(event['timestamp']/1000, tz=timezone.utc)
                    
                    # Print important lines
                    if any(keyword in message for keyword in ['START', 'END', 'REPORT', 'ERROR', 'Exception', 'SNS', 'Published', 'email', 'blocked', 'Blocked', 'SMS', 'notification']):
                        print(f"   [{timestamp.strftime('%H:%M:%S')}] {message[:100]}")
                    
            except Exception as e:
                print(f"   ⚠️ Error reading stream: {str(e)}")
        
    except Exception as e:
        print(f"❌ Error: {str(e)}")

# Check both Lambda logs
print("\n" + "█"*70)
print("█" + " "*68 + "█")
print("█" + "  LAMBDA CLOUDWATCH LOGS CHECK".center(68) + "█")
print("█" + " "*68 + "█")
print("█"*70)

check_lambda_logs("/aws/lambda/dev-soar-block-ip-action", "Block IP Action")
check_lambda_logs("/aws/lambda/dev-soar-email-action", "Email Action")

print("\n" + "="*70)
print("Log check complete!")
print("="*70 + "\n")
