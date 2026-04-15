import boto3

ssm = boto3.client('ssm', region_name='us-east-1')
cmds = [
    'sudo apt-get update && sudo apt-get install -y postgresql-client',
    'export PGPASSWORD="#Yn3w}#cB4p4\u0026%G6:\u0026F)1#W)}uPX"',
    'psql -h dev-db.cc32gw8ksrdp.us-east-1.rds.amazonaws.com -p 5432 -U postgres -d innovatech -c "TRUNCATE TABLE blocked_ips; TRUNCATE TABLE failed_auth_attempts;" || echo "Some tables missing, truncating what exists"'
]

# Run it on dev-grafana EC2 directly
res = ssm.send_command(
    InstanceIds=['i-0046027600c46dbd1'],
    DocumentName='AWS-RunShellScript',
    Parameters={'commands': cmds}
)

print("Command ID:", res['Command']['CommandId'])