import boto3
import json

logs_client = boto3.client('logs', region_name='us-east-1')

# Get the latest log streams
streams = logs_client.describe_log_streams(
    logGroupName='/aws/lambda/dev-soar-block-ip-action',
    orderBy='LastEventTime',
    descending=True,
    limit=3  # Get last 3 streams
)

for idx, stream in enumerate(streams.get('logStreams', [])[:3]):
    print(f"\n=== Stream {idx+1}: {stream['logStreamName']} ===")
    print(f"Created: {stream.get('creationTime')}")
    print(f"Events: {stream.get('storedBytes')} bytes")
    
    # Get all events from this stream
    events = logs_client.get_log_events(
        logGroupName='/aws/lambda/dev-soar-block-ip-action',
        logStreamName=stream['logStreamName'],
        limit=100
    )
    
    print(f"\nLog messages:")
    for event in events['events']:
        msg = event['message'].strip()
        # Skip empty lines and START/END lines unless they have errors
        if msg and ('INFO' in msg or 'ERROR' in msg or 'Connecting' in msg or 'Successfully' in msg or 'socket' in msg):
            print(f"  {msg[:120]}")
