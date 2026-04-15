import boto3
import os
import logging
import argparse

def get_boto3_client(aws_access_key_id=None, aws_secret_access_key=None, aws_session_token=None):
    """
    Returns a boto3 EC2 client using provided credentials or environment variables. Region is always us-east-1.
    """
    session_kwargs = {"region_name": "us-east-1"}
    if aws_access_key_id and aws_secret_access_key:
        session_kwargs["aws_access_key_id"] = aws_access_key_id
        session_kwargs["aws_secret_access_key"] = aws_secret_access_key
        if aws_session_token:
            session_kwargs["aws_session_token"] = aws_session_token
    return boto3.client("ec2", **session_kwargs)

def block_ip_in_grafana_nacl(ip_to_block, grafana_sg_id, aws_access_key_id=None, aws_secret_access_key=None, aws_session_token=None):
    """
    Blocks the given IP in the NACL associated with the subnet(s) of the Grafana security group.
    """
    ec2 = get_boto3_client(aws_access_key_id, aws_secret_access_key, aws_session_token)
    logging.basicConfig(level=logging.INFO, format='%(levelname)s: %(message)s')
    logger = logging.getLogger()
    logger.setLevel(logging.INFO)

    # 1. Find all ENIs using this Security Group
    nis = ec2.describe_network_interfaces(Filters=[{"Name": "group-id", "Values": [grafana_sg_id]}])
    if not nis.get("NetworkInterfaces"):
        logger.error(f"No ENIs found with SG {grafana_sg_id}")
        return False
    subnet_ids = list(set([eni["SubnetId"] for eni in nis["NetworkInterfaces"]]))
    success = True
    for subnet_id in subnet_ids:
        logger.info(f"Finding NACL for subnet: {subnet_id}")
        acls = ec2.describe_network_acls(Filters=[{"Name": "association.subnet-id", "Values": [subnet_id]}])
        if not acls.get("NetworkAcls"):
            logger.error(f"No NACL for subnet {subnet_id}")
            success = False
            continue
        nacl_id = acls["NetworkAcls"][0]["NetworkAclId"]
        entries = acls["NetworkAcls"][0]["Entries"]
        # Check if already blocked
        already_blocked = any(
            not entry["Egress"] and entry.get("CidrBlock") == f"{ip_to_block}/32" and entry.get("RuleAction") == "deny"
            for entry in entries
        )
        if already_blocked:
            logger.info(f"IP {ip_to_block} already blocked in NACL {nacl_id}")
            continue
        # Find next available rule number (1-99)
        used_rules = [entry["RuleNumber"] for entry in entries if not entry["Egress"]]
        rule_number = 1
        while rule_number in used_rules:
            rule_number += 1
        if rule_number >= 100:
            logger.error(f"No available rule slots in NACL {nacl_id}")
            success = False
            continue
        # Add deny rule
        try:
            ec2.create_network_acl_entry(
                NetworkAclId=nacl_id,
                RuleNumber=rule_number,
                Protocol="-1",
                RuleAction="deny",
                Egress=False,
                CidrBlock=f"{ip_to_block}/32"
            )
            logger.info(f"Blocked {ip_to_block} in NACL {nacl_id} with rule {rule_number}")
        except Exception as e:
            logger.error(f"Failed to block {ip_to_block} in NACL {nacl_id}: {e}")
            success = False
    return success

if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Block an IP in the NACL associated with Grafana's security group.")
    parser.add_argument("--ip", dest="ip_to_block", required=False, default=os.environ.get("IP_TO_BLOCK", "203.0.113.50"), help="IP address to block")
    parser.add_argument("--sg", dest="grafana_sg_id", required=False, default=os.environ.get("GRAFANA_SG_ID", "sg-xxxxxxxxxxxxxxxxx"), help="Grafana Security Group ID")
    parser.add_argument("--access-key", dest="aws_access_key_id", required=False, default=os.environ.get("AWS_ACCESS_KEY_ID"), help="AWS Access Key ID")
    parser.add_argument("--secret-key", dest="aws_secret_access_key", required=False, default=os.environ.get("AWS_SECRET_ACCESS_KEY"), help="AWS Secret Access Key")
    parser.add_argument("--session-token", dest="aws_session_token", required=False, default=os.environ.get("AWS_SESSION_TOKEN"), help="AWS Session Token (optional)")

    args = parser.parse_args()

    block_ip_in_grafana_nacl(
        args.ip_to_block,
        args.grafana_sg_id,
        args.aws_access_key_id,
        args.aws_secret_access_key,
        args.aws_session_token
    )