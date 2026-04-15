import os
import boto3
import psycopg2
import json

def lambda_handler(event, context):
    try:
        # Get DB credentials from Secrets Manager
        secrets_client = boto3.client('secretsmanager')
        secret_name = os.environ.get('DB_SECRET_NAME')
        if not secret_name:
            return {"statusCode": 500, "body": "DB_SECRET_NAME not configured"}
            
        secret_response = secrets_client.get_secret_value(SecretId=secret_name)
        db_creds = json.loads(secret_response['SecretString'])
        
        # Connect to RDS
        conn = psycopg2.connect(
            host=db_creds['host'],
            port=db_creds['port'],
            dbname=db_creds['dbname'],
            user=db_creds['username'],
            password=db_creds['password']
        )
        conn.autocommit = True
        cur = conn.cursor()
        
        sql = """
CREATE TABLE IF NOT EXISTS failed_auth_attempts (
    id SERIAL PRIMARY KEY,
    ip_address INET NOT NULL,
    service VARCHAR(50) NOT NULL,
    username VARCHAR(255),
    attempt_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    reason TEXT,
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_failed_auth_ip_time 
    ON failed_auth_attempts(ip_address, service, attempt_timestamp DESC);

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
);

CREATE INDEX IF NOT EXISTS idx_blocked_ip_status 
    ON blocked_ips(ip_address, service, status);

CREATE INDEX IF NOT EXISTS idx_blocked_ip_unblock_time 
    ON blocked_ips(unblock_at) WHERE status = 'active' AND unblock_at IS NOT NULL;
        """
        cur.execute(sql)
        cur.close()
        conn.close()
        
        return {
            'statusCode': 200,
            'body': json.dumps('Database initialization successful!')
        }
        
    except Exception as e:
        return {
            'statusCode': 500,
            'body': json.dumps({'error': str(e)})
        }
