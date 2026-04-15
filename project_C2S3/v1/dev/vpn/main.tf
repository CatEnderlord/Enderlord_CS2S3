
resource "aws_acm_certificate" "server" {
  private_key       = tls_private_key.server_k.private_key_pem
  certificate_body  = tls_locally_signed_cert.server_cert.cert_pem
  certificate_chain = tls_self_signed_cert.ca.cert_pem

  tags = {
    Name = "${var.project}-vpn-server-cert"
  }
}

resource "aws_acm_certificate" "client" {
  private_key       = tls_private_key.client_k.private_key_pem
  certificate_body  = tls_locally_signed_cert.client_cert.cert_pem
  certificate_chain = tls_self_signed_cert.ca.cert_pem

  tags = {
    Name = "${var.project}-vpn-client-cert"
  }
}

resource "aws_ec2_client_vpn_endpoint" "main" {
  description            = "${var.project} Client VPN"
  server_certificate_arn = aws_acm_certificate.server.arn
  client_cidr_block      = var.client_cidr
  split_tunnel           = true

  authentication_options {
    type                       = "certificate-authentication"
    root_certificate_chain_arn = aws_acm_certificate.client.arn
  }

  connection_log_options {
    enabled               = true
    cloudwatch_log_group  = aws_cloudwatch_log_group.vpn_lg.name
    cloudwatch_log_stream = aws_cloudwatch_log_stream.vpn_ls.name
  }

  tags = {
    Name = "${var.project}-vpn"
  }
}

resource "aws_ec2_client_vpn_network_association" "main" {
  client_vpn_endpoint_id = aws_ec2_client_vpn_endpoint.main.id
  subnet_id              = data.terraform_remote_state.vpc.outputs.hub_public_subnet_ids[0]
}

resource "aws_ec2_client_vpn_authorization_rule" "main" {
  client_vpn_endpoint_id = aws_ec2_client_vpn_endpoint.main.id
  target_network_cidr    = data.terraform_remote_state.vpc.outputs.hub_vpc_cidr
  authorize_all_groups   = true
  description            = "Allow all users to access the VPC"
}

# Authorization rule for monitoring VPC (Grafana)
resource "aws_ec2_client_vpn_authorization_rule" "monitoring" {
  client_vpn_endpoint_id = aws_ec2_client_vpn_endpoint.main.id
  target_network_cidr    = data.terraform_remote_state.vpc.outputs.monitoring_vpc_cidr
  authorize_all_groups   = true
  description            = "Allow all users to access the monitoring VPC (Grafana)"
}

# Route for monitoring VPC (Grafana)
resource "aws_ec2_client_vpn_route" "monitoring" {
  client_vpn_endpoint_id = aws_ec2_client_vpn_endpoint.main.id
  destination_cidr_block = data.terraform_remote_state.vpc.outputs.monitoring_vpc_cidr
  target_vpc_subnet_id   = data.terraform_remote_state.vpc.outputs.hub_public_subnet_ids[0]
  description            = "Route to monitoring VPC (Grafana)"
  depends_on = [
    aws_ec2_client_vpn_network_association.main,
    aws_ec2_client_vpn_authorization_rule.monitoring
  ]
}

# Removed route resource since AWS adds the VPC CIDR automatically when associating a subnet.

resource "aws_cloudwatch_log_group" "vpn_lg" {
  name = "${var.project}-vpn-lg"

  tags = {
    Name = "${var.project}-vpn-lg"
  }
}

resource "aws_cloudwatch_log_stream" "vpn_ls" {
  name           = "${var.project}-vpn-ls"
  log_group_name = aws_cloudwatch_log_group.vpn_lg.name
}

data "terraform_remote_state" "vpc" {
  backend = "local"
  config = {
    path = "${path.module}/../vpc/terraform.tfstate"
  }
}
