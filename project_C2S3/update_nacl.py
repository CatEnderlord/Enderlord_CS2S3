import sys

file_path = "C:/Users/costi/Desktop/Codes/Fonty's File/Fonty's Projects - Semester3/CaseStudy2/project_C2S3/v1/dev/lambda/src/block_ip_action/handler.py"
with open(file_path, "r", encoding="utf-8") as f:
    code = f.read()

# Replace function calls
code = code.replace("block_ip_in_security_group(ip_address_str, reason)", "block_ip_in_nacl(ip_address_str, reason)")
code = code.replace("block_ip_in_security_group(source_ip, reason)", "block_ip_in_nacl(source_ip, reason)")

# Replace old func string logic by extracting substring
start_str = 'def block_ip_in_security_group(ip_address_str, description="Blocked by SOAR IP blocking engine"):'
end_str = 'def block_ip_in_database('

if start_str in code and end_str in code:
    start_idx = code.find(start_str)
    end_idx = code.find(end_str)
    
    old_func = code[start_idx:end_idx]
    
    new_func = """def block_ip_in_nacl(ip_address_str, description="Blocked by SOAR IP blocking engine"):
    \"\"\"Add deny rule to Network ACL associated with Grafana's subnet for blocked IP\"\"\"
    try:
        if not GRAFANA_SECURITY_GROUP_ID:
            logger.warning("GRAFANA_SECURITY_GROUP_ID not set, skipping NACL update")
            return False
            
        # 1. Find all ENIs using this Security Group
        network_interfaces = ec2_client.describe_network_interfaces(
            Filters=[{'Name': 'group-id', 'Values': [GRAFANA_SECURITY_GROUP_ID]}]
        )
        
        if not network_interfaces.get('NetworkInterfaces'):
            logger.warning(f"No active ENIs found with SG {GRAFANA_SECURITY_GROUP_ID}")
            return False
            
        # Get unique subnets used by these network interfaces
        subnet_ids = list(set([eni['SubnetId'] for eni in network_interfaces['NetworkInterfaces']]))
        
        success = True
        
        # 2. Block the IP on the NACL associated with EACH subnet found (usually just 1 for Grafana)
        for subnet_id in subnet_ids:
            logger.info(f"Finding NACL for subnet: {subnet_id}")
            acls = ec2_client.describe_network_acls(
                Filters=[{'Name': 'association.subnet-id', 'Values': [subnet_id]}]
            )
            
            if not acls.get('NetworkAcls'):
                logger.error(f"Could not find Network ACL for subnet {subnet_id}")
                success = False
                continue
                
            nacl_id = acls['NetworkAcls'][0]['NetworkAclId']
            logger.info(f"Found Network ACL: {nacl_id}")
            
            entries = acls['NetworkAcls'][0]['Entries']
            
            # Check if exactly this IP is already denied on ingress
            already_blocked = False
            for entry in entries:
                if not entry['Egress'] and entry.get('CidrBlock') == f"{ip_address_str}/32" and entry.get('RuleAction') == 'deny':
                    already_blocked = True
                    break
            
            if already_blocked:
                logger.info(f"IP {ip_address_str} is already blocked in NACL {nacl_id}")
                continue
                
            # Find next lowest available rule number (between 1 and 99 for priority DENY rules)
            existing_rule_numbers = [entry['RuleNumber'] for entry in entries if not entry['Egress']]
            next_rule_number = 1
            while next_rule_number in existing_rule_numbers:
                next_rule_number += 1
                
            if next_rule_number >= 100:
                logger.error(f"All INGRESS priority deny rule slots (1-99) used in NACL {nacl_id}")
                success = False
                continue
                
            # Create Deny entry
            ec2_client.create_network_acl_entry(
                NetworkAclId=nacl_id,
                RuleNumber=next_rule_number,
                Protocol='-1',  # All protocols
                RuleAction='deny',
                Egress=False,   # Ingress rule
                CidrBlock=f"{ip_address_str}/32"
            )
            logger.info(f"Successfully added NACL deny rule {next_rule_number} for {ip_address_str} to {nacl_id}")
            
        return success
    
    except Exception as e:
        logger.error(f"Error updating NACL: {str(e)}", exc_info=True)
        return False


"""
    code = code[:start_idx] + new_func + code[end_idx:]
    with open(file_path, "w", encoding="utf-8") as f:
        f.write(code)
    print("SUCCESS: Code replaced!")
else:
    print("ERROR: Could not find start or end strings.")
