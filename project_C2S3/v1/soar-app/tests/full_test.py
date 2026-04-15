import boto3, json

print('Full Lambda Response Test...\n')
client = boto3.client('lambda', region_name='us-east-1')
response = client.invoke(
    FunctionName='dev-soar-block-ip-action',
    InvocationType='RequestResponse',
    Payload=json.dumps({
        'action': 'block',
        'ip_address': '10.0.3.216',
        'service': 'grafana',
        'reason': 'Final comprehensive test'
    })
)

print(f"Status Code: {response['StatusCode']}")
full_result = json.loads(response['Payload'].read())
print(f"Full Result:\n{json.dumps(full_result, indent=2)}\n")

# Check CloudWatch logs for detailed execution
import time, boto3, datetime
logs_client = boto3.client('logs', region_name='us-east-1')

try:
    # Get latest log stream
    streams = logs_client.describe_log_streams(
        logGroupName='/aws/lambda/dev-soar-block-ip-action',
        orderBy='LastEventTime',
        descending=True,
        limit=1
    )
    
    if streams['logStreams']:
        log_stream = streams['logStreams'][0]['logStreamName']
        print(f"Latest Log Stream: {log_stream}\n")
        
        # Get last few log events
        events = logs_client.get_log_events(
            logGroupName='/aws/lambda/dev-soar-block-ip-action',
            logStreamName=log_stream,
            limit=10
        )
        
        print("Recent Log Events:")
        for event in events['events'][-5:]:
            msg = event['message'].strip()
            if msg and not msg.startswith('END ') and not msg.startswith('REPORT '):
                print(f"  {msg[:200]}")
                
except Exception as e:
    print(f"Could not fetch logs: {e}")
