import psycopg2
import boto3, json

creds = json.loads(boto3.client('secretsmanager').get_secret_value(SecretId='dev/rds/credentials')['SecretString'])

# Connect with SSL disabled (if needed for debugging)
try:
    conn = psycopg2.connect(
        host=creds['host'], 
        database=creds['dbname'], 
        user=creds['username'], 
        password=creds['password'], 
        port=creds['port'],
        sslmode='disable'  # Try without SSL
    )
    cursor = conn.cursor()
    
    # Check existing tables
    cursor.execute("SELECT table_name FROM information_schema.tables WHERE table_schema = 'public'")
    tables = [row[0] for row in cursor.fetchall()]
    print(f"Existing tables: {tables}")
    
    if 'blocked_ips' not in tables:
        print("\nCreating blocked_ips table...")
        cursor.execute("""
        DROP TABLE IF EXISTS blocked_ips CASCADE;
        CREATE TABLE blocked_ips (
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
        """)
        conn.commit()
        print("✓ Table created")
    else:
        print("✓ blocked_ips table already exists")
        
    # Test insert
    cursor.execute("""
    INSERT INTO blocked_ips (ip_address, service, reason) 
    VALUES ('10.0.3.216'::inet, 'grafana', 'Test insert')
    ON CONFLICT (ip_address) DO UPDATE 
    SET blocked_at = CURRENT_TIMESTAMP, reason = EXCLUDED.reason, updated_at = CURRENT_TIMESTAMP
    """)
    conn.commit()
    print("✓ Test insert successful")
    
    cursor.close()
    conn.close()
    
except Exception as e:
    print(f"Error: {e}")
    import traceback
    traceback.print_exc()
