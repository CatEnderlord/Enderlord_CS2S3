output "public_zone_id" {
  description = "Public hosted zone ID for enderinnovatech.com"
  value       = aws_route53_zone.public.zone_id
}

output "public_zone_arn" {
  description = "Public hosted zone ARN"
  value       = aws_route53_zone.public.arn
}

output "public_zone_name_servers" {
  description = "Name servers for public zone (update domain registrar with these)"
  value       = aws_route53_zone.public.name_servers
}

output "private_zone_id" {
  value = aws_route53_zone.private.zone_id
}

output "private_zone_arn" {
  value = aws_route53_zone.private.arn
}
