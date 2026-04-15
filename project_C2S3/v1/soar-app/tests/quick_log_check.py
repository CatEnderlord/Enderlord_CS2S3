import boto3
import json

logs_client = boto3.client('logs', region_name='us-east-1')

# Get the latest log stream
streams = logs_client.describe_log_streams(
    logGroupName='/aws/lambda/dev-soar-block-ip-action',
    orderBy='LastEventTime',
    descending=True,
    limit=1
)

if streams.get('logStreams'):
    stream = streams['logStreams'][0]
    print(f"📋 Latest stream: {stream['logStreamName']}")
    
    # Get events
    events = logs_client.get_log_events(
        logGroupName='/aws/lambda/dev-soar-block-ip-action',
        logStreamName=stream['logStreamName'],
        limit=100
    )
    
    print(f"\n📄 Key log entries:")
    for event in events['events'][-30:]:
        msg = event['message'].strip()
        if msg and any(x in msg.upper() for x in ['INFO', 'ERROR', 'RECEIVED', 'DATABASE', 'CONNECTING', 'PUBLISHED', 'SUCCESSFULLY', 'SOCKET']):
            print(f"   {msg[:160]}")
