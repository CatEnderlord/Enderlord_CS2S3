import boto3
import json
import time

logs_client = boto3.client('logs', region_name='us-east-1')

print("⏳ Checking latest Lambda execution logs...")
time.sleep(3)

# Get the latest log stream
streams = logs_client.describe_log_streams(
    logGroupName='/aws/lambda/dev-soar-block-ip-action',
    orderBy='LastEventTime',
    descending=True,
    limit=1
)

if streams.get('logStreams'):
    stream = streams['logStreams'][0]
    print(f"\n📋 Stream: {stream['logStreamName']}")
    print(f"   Created: {stream.get('creationTime')}")
    
    # Get events
    events = logs_client.get_log_events(
        logGroupName='/aws/lambda/dev-soar-block-ip-action',
        logStreamName=stream['logStreamName'],
        limit=100
    )
    
    print(f"\n📄 Last events from Lambda:")
    for event in events['events'][-25:]:
        msg = event['message'].strip()
        if msg:
            # Show important messages
            if any(x in msg for x in ['INFO', 'ERROR', 'Received', 'Successfully', 'Database', 'Connecting', 'Published', 'SUCCESS', 'error']):
                print(f"   {msg[:140]}")
