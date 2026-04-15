import sys
import boto3
import json
import time

# Configure UTF-8 encoding for Windows console
if sys.stdout.encoding and 'utf' not in sys.stdout.encoding.lower():
    sys.stdout.reconfigure(encoding='utf-8')

lambda_client = boto3.client('lambda', region_name='us-east-1')
payload = {
    'action': 'block',
    'ip_address': '10.0.3.216',
    'service': 'grafana',
    'reason': 'ZIP structure fix test'
}

print('🧪 Testing Lambda after ZIP structure fix...')
response = lambda_client.invoke(
    FunctionName='dev-soar-block-ip-action',
    InvocationType='RequestResponse',
    Payload=json.dumps(payload)
)

result = json.loads(response['Payload'].read().decode('utf-8'))
print('\n✓ Lambda Response:')
print(json.dumps(result, indent=2))

# Check if this is the CORRECT response
if 'IP blocked successfully' in str(result):
    print('\n✅ SUCCESS! Lambda is now executing the handler code!')
    print('📧 Email should be sent to prodanalexia340@gmail.com via SNS')
else:
    print('\n❌ Still getting wrong response')
