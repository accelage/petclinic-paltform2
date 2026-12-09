# Look up Existing Route 53 Hosted Zone (created externally, e.g. topedavidspetclinic.online)
data "aws_route53_zone" "main" {
  name         = var.domain_name
  private_zone = false
}

# ACM Certificate for Wildcard Domain
resource "aws_acm_certificate" "cert" {
  domain_name       = "*.${var.domain_name}"
  validation_method = "DNS"

  subject_alternative_names = [
    var.domain_name
  ]

  lifecycle {
    create_before_destroy = true
  }

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-cert"
    }
  )
}

# Route 53 DNS Validation Records in the existing hosted zone
resource "aws_route53_record" "cert_validation" {
  for_each = {
    for dvo in aws_acm_certificate.cert.domain_validation_options : dvo.domain_name => {
      name   = dvo.resource_record_name
      record = dvo.resource_record_value
      type   = dvo.resource_record_type
    }
  }

  allow_overwrite = true
  name            = each.value.name
  records         = [each.value.record]
  ttl             = 60
  type            = each.value.type
  zone_id         = data.aws_route53_zone.main.zone_id
}

# ACM Certificate Validation
resource "aws_acm_certificate_validation" "cert" {
  certificate_arn         = aws_acm_certificate.cert.arn
  validation_record_fqdns = [for record in aws_route53_record.cert_validation : record.fqdn]
}

# Route 53 Alias Record pointing to Kubernetes ALB
# Note: Requires manual input of alb_dns_name and alb_hosted_zone_id once ALB is created
# When create_dns_record = false, this resource is not created (count = 0)
resource "aws_route53_record" "alb_alias" {
  count   = var.create_dns_record && var.alb_dns_name != "" && var.alb_hosted_zone_id != "" ? 1 : 0
  zone_id = data.aws_route53_zone.main.zone_id
  name    = var.environment == "prod" ? var.domain_name : "petclinic-${var.environment}.${var.domain_name}"
  type    = "A"

  alias {
    name                   = var.alb_dns_name
    zone_id                = var.alb_hosted_zone_id
    evaluate_target_health = true
  }
}
