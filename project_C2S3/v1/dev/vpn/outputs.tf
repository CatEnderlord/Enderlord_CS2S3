
output "client_vpn_endpoint_id" {
  value = aws_ec2_client_vpn_endpoint.main.id
}

output "client_vpn_endpoint_dns_name" {
  value = aws_ec2_client_vpn_endpoint.main.dns_name
}

output "grafana_url" {
  value = var.grafana_url
}

output "ca_cert" {
  value = tls_self_signed_cert.ca.cert_pem
  sensitive = true
}
output "client_cert" {
  value = tls_locally_signed_cert.client_cert.cert_pem
  sensitive = true
}
output "client_key" {
  value = tls_private_key.client_k.private_key_pem
  sensitive = true
}

