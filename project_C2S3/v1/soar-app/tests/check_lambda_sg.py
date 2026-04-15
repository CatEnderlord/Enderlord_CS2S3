import boto3

ec2_client = boto3.client('ec2', region_name='us-east-1')

# Check security group detail
print("🔐 Lambda Security Group Details...")
try:
    sgs = ec2_client.describe_security_groups(
        GroupIds=['sg-02ea2dd3b828b69e4']
    )
    
    for sg in sgs['SecurityGroups']:
        print(f"\n✓ Group: {sg['GroupId']} ({sg['GroupName']})")
        print(f"  VPC: {sg['VpcId']}")
        
        print(f"\n  📤 EGRESS Rules ({len(sg['IpPermissionsEgress'])} total):")
        for rule in sg['IpPermissionsEgress']:
            proto = rule.get('IpProtocol', '-1')
            port_from = rule.get('FromPort', 'Any')
            port_to = rule.get('ToPort', 'Any')
            
            # Check for SG references
            for sg_ref in rule.get('UserIdGroupPairs', []):
                print(f"    - {proto:4s} | Ports: {port_from}-{port_to} | SG: {sg_ref['GroupId']}")
            
            # Check for CIDR blocks
            for cidr in rule.get('IpRanges', []):
                print(f"    - {proto:4s} | Ports: {port_from}-{port_to} | CIDR: {cidr['CidrIp']}")
        
        # Check ingress rules for completeness
        print(f"\n  📥 INGRESS Rules ({len(sg['IpPermissions'])} total):")
        if not sg['IpPermissions']:
            print("     (None - Lambda doesn't need inbound rules)") 
            
except Exception as e:
    print(f"❌ Error: {str(e)}")
    import traceback
    traceback.print_exc()
