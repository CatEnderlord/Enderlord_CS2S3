#!/usr/bin/env python3
import sys
import boto3
import json
import time

# Configure UTF-8 encoding for Windows console
if sys.stdout.encoding and 'utf' not in sys.stdout.encoding.lower():
    sys.stdout.reconfigure(encoding='utf-8')

lambda_client = boto3.client('lambda', region_name='us-east-1')
logs_client = boto3.client('logs', region_name='us-east-1')

payload = {
    'action': 'block',
    'ip_address': '10.0.3.216',
    'service': 'grafana',
    'reason': 'After redeploy test'
}

print('✓ Invoking Lambda...')
response = lambda_client.invoke(
    FunctionName='dev-soar-block-ip-action',
    InvocationType='RequestResponse',
    Payload=json.dumps(payload)
)

result = json.loads(response['Payload'].read().decode('utf-8'))
print('✓ Response:')
print(json.dumps(result, indent=2))

time.sleep(3)

# Check immediate logs
streams = logs_client.describe_log_streams(
    logGroupName='/aws/lambda/dev-soar-block-ip-action',
    orderBy='LastEventTime',
    descending=True,
    limit=1
)

if streams.get('logStreams'):
    stream = streams['logStreams'][0]
    print(f'\n✓ Latest log stream: {stream["logStreamName"]}')
    
    events = logs_client.get_log_events(
        logGroupName='/aws/lambda/dev-soar-block-ip-action',
        logStreamName=stream['logStreamName'],
        limit=50
    )
    
    print('\n✓ Latest log entries:')
    for event in events['events'][-15:]:
        msg = event['message'].strip()
        if len(msg) > 0 and not msg.startswith('{'):
            print(f"   {msg[:120]}")
