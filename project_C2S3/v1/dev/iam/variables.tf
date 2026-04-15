variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "monitoring_vpc_cidr" {
  description = "Monitoring VPC CIDR block"
  type        = string
  default     = "10.2.0.0/16"
}

variable "vpn_bgp_asn" {
  description = "VPN BGP ASN"
  type        = number
  default     = 65000
}
