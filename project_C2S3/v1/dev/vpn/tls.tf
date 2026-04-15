# Generate CA
resource "tls_private_key" "ca" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_self_signed_cert" "ca" {
  private_key_pem   = tls_private_key.ca.private_key_pem
  is_ca_certificate = true

  subject {
    common_name  = "vpn-ca"
    organization = "vpn"
  }

  validity_period_hours = 87600
  allowed_uses = [
    "cert_signing",
    "crl_signing",
  ]
}

# Generate Server Cert
resource "tls_private_key" "server_k" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_cert_request" "server_req" {
  private_key_pem = tls_private_key.server_k.private_key_pem

  subject {
    common_name  = "vpn-server.demo.local"
    organization = "vpn"
  }
  
  dns_names = ["vpn-server.demo.local"]
}

resource "tls_locally_signed_cert" "server_cert" {
  cert_request_pem   = tls_cert_request.server_req.cert_request_pem
  ca_private_key_pem = tls_private_key.ca.private_key_pem
  ca_cert_pem        = tls_self_signed_cert.ca.cert_pem

  validity_period_hours = 87600
  allowed_uses = [
    "key_encipherment",
    "digital_signature",
    "server_auth",
  ]
}

# Generate Client Cert
resource "tls_private_key" "client_k" {
  algorithm = "RSA"
  rsa_bits  = 2048
}

resource "tls_cert_request" "client_req" {
  private_key_pem = tls_private_key.client_k.private_key_pem

  subject {
    common_name  = "vpn-client"
    organization = "vpn"
  }
}

resource "tls_locally_signed_cert" "client_cert" {
  cert_request_pem   = tls_cert_request.client_req.cert_request_pem
  ca_private_key_pem = tls_private_key.ca.private_key_pem
  ca_cert_pem        = tls_self_signed_cert.ca.cert_pem

  validity_period_hours = 87600
  allowed_uses = [
    "key_encipherment",
    "digital_signature",
    "client_auth",
  ]
}
