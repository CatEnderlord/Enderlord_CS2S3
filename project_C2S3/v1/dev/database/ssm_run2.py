import boto3
import time

ssm = boto3.client('ssm', region_name='us-east-1')

script = """#!/bin/bash
apt-get update
DEBIAN_FRONTEND=noninteractive apt-get install -y postgresql-client
cat << 'SQLEOF' > /tmp/init.sql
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
SQLEOF

export PGPASSWORD="{DpJV%9&sh_k!a>B+s%wyN_=[YE*"
psql -h "dev-db.csfwe4k4qbdd.us-east-1.rds.amazonaws.com" -p 5432 -U postgres -d innovatech -f /tmp/init.sql
"""

try:
    response = ssm.send_command(
        InstanceIds=['i-042b663e0ddc08ee0'],
        DocumentName='AWS-RunShellScript',
        Parameters={'commands': [script]}
    )

    command_id = response['Command']['CommandId']
    print(f"Command ID {command_id}")
    
    # Wait for completion
    for i in range(12):
        time.sleep(5)
        res = ssm.get_command_invocation(CommandId=command_id, InstanceId='i-042b663e0ddc08ee0')
        status = res.get('Status')
        if status in ['Success', 'Failed', 'Cancelled']:
            break
        print(f"Status: {status}...")
        
    print("----- STDOUT -----")
    print(res.get('StandardOutputContent'))
    print("----- STDERR -----")
    print(res.get('StandardErrorContent'))
except Exception as e:
    print(f"Error: {e}")
