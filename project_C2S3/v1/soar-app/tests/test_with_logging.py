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
    'reason': 'Testing Lambda with better error logging'
}

print('🧪 Invoking Lambda with improved logging...')
try:
    response = lambda_client.invoke(
        FunctionName='dev-soar-block-ip-action',
        InvocationType='RequestResponse',  
        Payload=json.dumps(payload)
    )
    result = json.loads(response['Payload'].read().decode('utf-8'))
    print(f'✓ Response: {json.dumps(result, indent=2)[:200]}')
except Exception as e:
    print(f'⚠️  Exception: {str(e)[:100]}')

time.sleep(2)

# Check logs
print('\n📋 Latest Lambda logs:')
streams = logs_client.describe_log_streams(
    logGroupName='/aws/lambda/dev-soar-block-ip-action',
    orderBy='LastEventTime',
    descending=True,
    limit=1
)

if streams.get('logStreams'):
    stream = streams['logStreams'][0]
    events = logs_client.get_log_events(
        logGroupName='/aws/lambda/dev-soar-block-ip-action',
        logStreamName=stream['logStreamName'],
        limit=100
    )
    
    # Show all logs from latest invocation
    for event in events['events'][-20:]:
        msg = event['message'].strip()
        if msg and not msg.startswith('REPORT'):
            print(f'  {msg[:150]}')
