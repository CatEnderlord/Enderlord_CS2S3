#!/usr/bin/env python3
"""
Debug Lambda invocation to trace the actual payload and response
"""

import boto3
import json

lambda_client = boto3.client('lambda', region_name='us-east-1')
logs_client = boto3.client('logs', region_name='us-east-1')

test_ip = "10.0.3.216"

print("\n" + "="*70)
print("LAMBDA INVOCATION DEBUG TEST")
print("="*70)

# Prepare payload exactly as test script does
payload = {
    'action': 'block',
    'ip_address': test_ip,
    'service': 'grafana',
    'reason': 'Test blocking from debug script'
}

print(f"\n📤 Sending payload:")
print(json.dumps(payload, indent=2))

# Invoke Lambda
response = lambda_client.invoke(
    FunctionName='dev-soar-block-ip-action',
    InvocationType='RequestResponse',
    Payload=json.dumps(payload)
)

print(f"\n📥 Lambda Response Status Code: {response['StatusCode']}")

if 'Payload' in response:
    result = json.loads(response['Payload'].read().decode('utf-8'))
    print(f"📥 Lambda Response Body:")
    print(json.dumps(result, indent=2))
    
    # Check if it's the action=block response or the SQS fallback response
    if 'IP blocked successfully' in str(result):
        print("\n✅ CORRECT: Received 'IP blocked successfully' response")
        print("   This means SNS notification SHOULD have been published!")
    elif 'IP blocking action completed' in str(result):
        print("\n⚠️  WRONG: Received 'IP blocking action completed' response")
        print("   This is the SQS fallback path - action field not recognized!")
    
    # Show logs
    print("\n📋 Checking logs immediately after invocation...")
    
    import time
    time.sleep(2)
    
    try:
        streams_response = logs_client.describe_log_streams(
            logGroupName='/aws/lambda/dev-soar-block-ip-action',
            orderBy='LastEventTime',
            descending=True,
            limit=1
        )
        
        if 'logStreams' in streams_response and len(streams_response['logStreams']) > 0:
            stream_name = streams_response['logStreams'][0]['logStreamName']
            events_response = logs_client.get_log_events(
                logGroupName='/aws/lambda/dev-soar-block-ip-action',
                logStreamName=stream_name,
                limit=50
            )
            
            print(f"\n📄 Latest log entries:")
            for event in events_response['events'][-10:]:
                msg = event['message'].strip()
                if any(x in msg for x in ['INFO', 'ERROR', 'Published', 'SNS', 'blocked', 'Blocked']):
                    print(f"   {msg[:100]}")
    except Exception as e:
        print(f"   Could not retrieve logs: {e}")

print("\n" + "="*70 + "\n")
