import boto3, json

client = boto3.client('secretsmanager', region_name='us-east-1')

# Create properly formatted JSON secret
secret = {
    'username': 'postgres',
    'password': 'Dev1nvtech!234567890@',
    'engine': 'postgres',
    'host': 'dev-db.cc32gw8ksrdp.us-east-1.rds.amazonaws.com',
    'port': 5432,
    'dbname': 'innovatech'
}

# Update secret with proper JSON
client.put_secret_value(
    SecretId='dev/rds/credentials',
    SecretString=json.dumps(secret)
)

print('✓ Secret updated with valid JSON format')

# Verify
resp = client.get_secret_value(SecretId='dev/rds/credentials')
verify = json.loads(resp['SecretString'])
print(f'✓ Verified fields: {list(verify.keys())}')
has_password = 'password' in verify
print(f'✓ Has password field: {has_password}')
