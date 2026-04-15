import psycopg2
import boto3
import json

# Get credentials from Secrets Manager
secrets_client = boto3.client('secretsmanager', region_name='us-east-1')
response = secrets_client.get_secret_value(SecretId='dev/rds/credentials')
credentials = json.loads(response['SecretString'])

# Connect to RDS
conn = psycopg2.connect(
    host=credentials['host'],
    database=credentials['dbname'],
    user=credentials['username'],
    password=credentials['password'],
    port=credentials['port']
)
cursor = conn.cursor()

# Create tables
sql_commands = [
    """
    CREATE TABLE IF NOT EXISTS failed_auth_attempts (
        id SERIAL PRIMARY KEY,
        ip_address INET NOT NULL,
        service VARCHAR(50) NOT NULL,
        username VARCHAR(255),
        attempt_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        reason TEXT,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )
    """,
    """
    CREATE INDEX IF NOT EXISTS idx_failed_auth_ip_time 
    ON failed_auth_attempts(ip_address, service, attempt_timestamp DESC)
    """,
    """
    CREATE TABLE IF NOT EXISTS blocked_ips (
        id SERIAL PRIMARY KEY,
        ip_address INET NOT NULL UNIQUE,
        service VARCHAR(50) NOT NULL,
        reason TEXT,
        blocked_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        unblock_at TIMESTAMP,
        status VARCHAR(20) DEFAULT 'active',
        blocked_by VARCHAR(255) DEFAULT 'soar-rule-engine',
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    )
    """,
    """
    CREATE INDEX IF NOT EXISTS idx_blocked_ip_status 
    ON blocked_ips(ip_address, service, status)
    """,
    """
    CREATE INDEX IF NOT EXISTS idx_blocked_ip_unblock_time 
    ON blocked_ips(unblock_at) WHERE status = 'active' AND unblock_at IS NOT NULL
    """
]

for sql in sql_commands:
    try:
        cursor.execute(sql)
        print(f'✓ Executed: {sql.strip()[:60]}...')
    except Exception as e:
        print(f'Error: {e}')

conn.commit()
cursor.close()
conn.close()

print('\n✓ Database schema initialized successfully!')
