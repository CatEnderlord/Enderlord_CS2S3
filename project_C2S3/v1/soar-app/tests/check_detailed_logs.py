#!/usr/bin/env python3
"""
Check detailed Lambda logs for errors
"""

import boto3
from datetime import datetime, timezone

logs_client = boto3.client('logs', region_name='us-east-1')

print("\n" + "="*70)
print("DETAILED LAMBDA LOG CHECK")
print("="*70)

try:
    # Get most recent log stream
    streams = logs_client.describe_log_streams(
        logGroupName='/aws/lambda/dev-soar-block-ip-action',
        orderBy='LastEventTime',
        descending=True,
        limit=1
    )
    
    if not streams.get('logStreams'):
        print("No log streams found")
    else:
        stream = streams['logStreams'][0]
        stream_name = stream['logStreamName']
        
        print(f"\n📄 Stream: {stream_name}")
        print(f"   Last Event: {datetime.fromtimestamp(stream['lastEventTimestamp']/1000, tz=timezone.utc)}")
        
        # Get all events from this stream
        events = logs_client.get_log_events(
            logGroupName='/aws/lambda/dev-soar-block-ip-action',
            logStreamName=stream_name,
            limit=200
        )
        
        print(f"\n📋 All log events ({len(events.get('events', []))} total):")
        print("   " + "─"*66)
        
        for event in events.get('events', []):
            timestamp = datetime.fromtimestamp(event['timestamp']/1000, tz=timezone.utc)
            msg = event['message'].strip()
            
            # Print everything - we want to see errors
            if len(msg) > 0 and msg not in ['START', 'END'] and not msg.startswith('{'):
                print(f"   [{timestamp.strftime('%H:%M:%S')}] {msg}")

except Exception as e:
    print(f"Error: {e}")
    import traceback
    traceback.print_exc()

print("\n" + "="*70 + "\n")
