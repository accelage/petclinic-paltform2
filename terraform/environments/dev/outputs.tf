# VPC Outputs
output "vpc_id" {
  description = "VPC ID"
  value       = module.vpc.vpc_id
}

output "vpc_cidr" {
  description = "VPC CIDR block"
  value       = module.vpc.vpc_cidr
}

output "subnet_ids" {
  description = "Public subnet IDs"
  value       = module.vpc.subnet_ids
}

output "internet_gateway_id" {
  description = "Internet Gateway ID"
  value       = module.vpc.internet_gateway_id
}

output "route_table_id" {
  description = "Route table ID for public subnets"
  value       = module.vpc.route_table_id
}

# EKS Outputs (uncomment when EKS module is enabled)
# output "eks_cluster_name" {
#   description = "EKS cluster name"
#   value       = module.eks.cluster_name
# }
#
# output "eks_cluster_endpoint" {
#   description = "EKS cluster endpoint"
#   value       = module.eks.cluster_endpoint
# }
#
# output "eks_cluster_certificate_authority_data" {
#   description = "EKS cluster CA certificate"
#   value       = module.eks.cluster_certificate_authority_data
# }
#
# output "eks_node_role_arn" {
#   description = "EKS node IAM role ARN"
#   value       = module.eks.node_role_arn
# }
#
# output "oidc_provider_arn" {
#   description = "OIDC provider ARN for IRSA"
#   value       = module.eks.oidc_provider_arn
# }

# ECR Outputs
output "ecr_repository_urls" {
  description = "Map of service names to ECR repository URLs"
  value       = module.ecr.repository_urls
}

# RDS Outputs (uncomment when RDS module is enabled)
# output "rds_endpoint" {
#   description = "RDS instance endpoint"
#   value       = module.rds.endpoint
#   sensitive   = true
# }
#
# output "rds_port" {
#   description = "RDS instance port"
#   value       = module.rds.port
# }
#
# output "rds_db_name" {
#   description = "RDS database name"
#   value       = module.rds.db_name
# }

/* # DNS Outputs
output "route53_zone_id" {
  description = "Route 53 hosted zone ID"
  value       = module.dns.zone_id
}

output "route53_name_servers" {
  description = "Route 53 name servers"
  value       = module.dns.name_servers
}

output "acm_certificate_arn" {
  description = "ACM certificate ARN"
  value       = module.dns.certificate_arn
} */

output "lb_controller_role_arn" {
  description = "IAM role ARN for AWS Load Balancer Controller IRSA"
  value       = module.eks.lb_controller_role_arn
}

# Secrets Outputs
output "openai_secret_arn" {
  description = "OpenAI API key secret ARN"
  value       = module.secrets.openai_secret_arn
  sensitive   = true
}

output "eso_role_arn" {
  description = "IAM role ARN for External Secrets Operator IRSA"
  value       = module.secrets.eso_role_arn
}

# Karpenter Outputs
output "cluster_name" {
  description = "EKS cluster name"
  value       = module.eks.cluster_name
}

output "karpenter_role_arn" {
  description = "Karpenter controller IRSA role ARN"
  value       = module.karpenter.karpenter_role_arn
}

output "karpenter_queue_name" {
  description = "SQS interruption queue name"
  value       = module.karpenter.karpenter_queue_name
}

output "karpenter_instance_profile_name" {
  description = "Instance profile name for Karpenter nodes"
  value       = module.karpenter.karpenter_instance_profile_name
}