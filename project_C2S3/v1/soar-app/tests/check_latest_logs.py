import boto3

logs = boto3.client('logs', region_name='us-east-1')

# Get the latest log stream
streams = logs.describe_log_streams(
    logGroupName='/aws/lambda/dev-soar-block-ip-action',
    orderBy='LastEventTime',
    descending=True,
    limit=1
)

if streams.get('logStreams'):
    stream = streams['logStreams'][0]
    print(f"Latest stream: {stream['logStreamName']}")
    print(f"Stream created: {stream.get('creationTime')}")
    
    # Get events from this stream
    events = logs.get_log_events(
        logGroupName='/aws/lambda/dev-soar-block-ip-action',
        logStreamName=stream['logStreamName'],
        limit=50
    )
    
    print(f"\n📋 Latest {len(events['events'])} log events:")
    for event in events['events'][-15:]:
        msg = event['message'].strip()
        if msg:
            print(f"  {msg[:120]}")
