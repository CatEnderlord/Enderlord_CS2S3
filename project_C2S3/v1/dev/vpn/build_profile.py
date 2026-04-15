
import os
import subprocess

# Get the directory of the script
script_dir = os.path.dirname(os.path.realpath(__file__))

# Get Terraform outputs
try:
    dns_name = subprocess.check_output(["terraform", "output", "-raw", "client_vpn_endpoint_dns_name"], cwd=script_dir).decode("utf-8").strip()
    endpoint_id = subprocess.check_output(["terraform", "output", "-raw", "client_vpn_endpoint_id"], cwd=script_dir).decode("utf-8").strip()
except subprocess.CalledProcessError as e:
    print(f"Error getting Terraform outputs: {e}")
    exit(1)

# Export the client configuration
try:
    config = subprocess.check_output(["aws", "ec2", "export-client-vpn-client-configuration", "--client-vpn-endpoint-id", endpoint_id, "--output", "text", "--region", "us-east-1"]).decode("utf-8")
    config = config.replace('\r\n', '\n')
    dns_name_base = dns_name.lstrip("*.")
    config = config.replace(f"remote {dns_name_base}", f"remote asdfa.{dns_name_base}")
except subprocess.CalledProcessError as e:
    print(f"Error exporting client VPN configuration: {e}")
    exit(1)

# Read the certificate files from terraform output directly
try:
    ca_cert = subprocess.check_output(["terraform", "output", "-raw", "ca_cert"], cwd=script_dir).decode("utf-8")
    client_cert = subprocess.check_output(["terraform", "output", "-raw", "client_cert"], cwd=script_dir).decode("utf-8")
    client_key = subprocess.check_output(["terraform", "output", "-raw", "client_key"], cwd=script_dir).decode("utf-8")
except subprocess.CalledProcessError as e:
    print(f"Error reading certificates from terraform output: {e}")
    exit(1)

# Append the certificates to the configuration
config += f"\n<ca>\n{ca_cert}\n</ca>"
config += f"\n<cert>\n{client_cert}\n</cert>"
config += f"\n<key>\n{client_key}\n</key>"

# Write the new configuration file
output_file = os.path.join(script_dir, f"{endpoint_id}.ovpn")
with open(output_file, "w", newline="") as f:
    f.write(config)

print(f"Successfully created OpenVPN profile: {output_file}")
