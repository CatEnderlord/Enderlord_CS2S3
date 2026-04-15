import boto3

ec2_client = boto3.client('ec2', region_name='us-east-1')

# Check all security group rules for Lambda SG
print("🔐 Checking ALL security group rules for Lambda...")
try:
    sgs = ec2_client.describe_security_group_rules(
        Filters=[
            {'Name': 'group-id', 'Values': ['sg-02ea2dd3b828b69e4']},
            {'Name': 'is-egress', 'Values': ['true']}
        ]
    )
    
    print(f"\n📤 Egress rules ({len(sgs['SecurityGroupRules'])} total):")
    for rule in sgs['SecurityGroupRules']:
        proto = rule.get('IpProtocol', 'N/A')
        port_from = rule.get('FromPort', 'N/A')
        port_to = rule.get('ToPort', 'N/A')
        sg_ref = rule.get('ReferencedGroupInfo', {}).get('GroupId', 'N/A')
        cidr = rule.get('CidrIpv4', 'N/A')
        
        target = f"SG: {sg_ref}" if sg_ref != 'N/A' else f"CIDR: {cidr}"
        print(f"  - Protocol: {proto:4s} | Ports: {str(port_from):5s}-{str(port_to):5s} | Target: {target}")
        
except Exception as e:
    print(f"❌ Error: {str(e)}")
