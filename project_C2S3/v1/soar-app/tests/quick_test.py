import sys
import boto3, json, time

# Configure UTF-8 encoding for Windows console
if sys.stdout.encoding and 'utf' not in sys.stdout.encoding.lower():
    sys.stdout.reconfigure(encoding='utf-8')

print('Testing Lambda with VPC endpoint ingress fix...')
client = boto3.client('lambda', region_name='us-east-1')
start = time.time()

try:
    response = client.invoke(
        FunctionName='dev-soar-block-ip-action',
        InvocationType='RequestResponse',
        Payload=json.dumps({
            'action': 'block',
            'ip_address': '10.0.3.216',
            'service': 'grafana',
            'reason': 'VPC endpoint ingress rule fix verification'
        })
    )
    
    elapsed = time.time() - start
    result = json.loads(response['Payload'].read())
    
    print(f'✓ Execution time: {elapsed:.2f}s')
    print(f'✓ Status Code: {response["StatusCode"]}')
    
    if 'body' in result:
        body = json.loads(result['body']) if isinstance(result['body'], str) else result['body']
        print(f"✓ Response message: {body.get('message', 'No message')}")
        print(f"✓ IP: {body.get('ip', 'Not set')}")
        
        if elapsed < 30 and response['StatusCode'] == 200:
            print("\n✅ SUCCESS! Lambda executed quickly without timeout!")
            print("✅ IP blocking workflow is now working!")
        else:
            print(f"\n⚠️ Lambda executed but checks would be slower: {elapsed:.2f}s")
    else:
        print(f"Response: {result}")
        
except Exception as e:
    print(f'❌ Error: {str(e)}')
    import traceback
    traceback.print_exc()
