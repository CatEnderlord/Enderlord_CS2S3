import boto3

rds_client = boto3.client('rds', region_name='us-east-1')
ec2_client = boto3.client('ec2', region_name='us-east-1')

# Check RDS instances
print("📊 Checking RDS instances...")
try:
    dbs = rds_client.describe_db_instances()
    if dbs['DBInstances']:
        for db in dbs['DBInstances']:
            print(f"\n✓ Database: {db['DBInstanceIdentifier']}")
            print(f"  Status: {db['DBInstanceStatus']}")
            print(f"  Endpoint: {db.get('Endpoint', {}).get('Address', 'Not available')}")
            print(f"  Port: {db.get('Endpoint', {}).get('Port', 'Not available')}")
    else:
        print("⚠️  No RDS instances found!")
except Exception as e:
    print(f"❌ Error checking RDS: {str(e)}")

# Check security groups
print("\n\n 🔐 Checking security groups...")
try:
    # Check Lambda SG
    sgs = ec2_client.describe_security_groups(
        GroupIds=['sg-02ea2dd3b828b69e4']  # Lambda SG from earlier output
    )
    for sg in sgs['SecurityGroups']:
        print(f"\n✓ Lambda SG: {sg['GroupId']}")
        print(f"  Egress rules:")
        for rule in sg.get('IpPermissionsEgress', [])[:5]:
            proto = rule.get('IpProtocol', '-1')
            port_from = rule.get('FromPort', 'N/A')
            port_to = rule.get('ToPort', 'N/A')
            print(f"    - Protocol: {proto}, Ports: {port_from}-{port_to}")
except Exception as e:
    print(f"❌ Error checking SG: {str(e)}")
