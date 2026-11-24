# Local variables
locals {
  common_tags = {
    Project     = var.project
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}

# Import VPC module
module "vpc" {
  source = "../../modules/vpc"

  project            = var.project
  environment        = var.environment
  aws_region         = var.aws_region
  vpc_cidr           = var.vpc_cidr
  availability_zones = var.availability_zones

  tags = {}
}

# Import EKS module
module "eks" {
  source = "../../modules/eks"

  project                = var.project
  environment            = var.environment
  aws_region             = var.aws_region
  vpc_id                 = module.vpc.vpc_id
  subnet_ids             = module.vpc.subnet_ids
  cluster_sg_id          = module.vpc.eks_cluster_sg_id
  node_sg_id             = module.vpc.eks_node_sg_id

  eks_cluster_version    = var.eks_cluster_version
  eks_node_instance_type = var.eks_node_instance_type
  eks_node_desired_size  = var.eks_node_desired_size
  eks_node_min_size      = var.eks_node_min_size
  eks_node_max_size      = var.eks_node_max_size

  tags = {}
}

# Import ECR module (uncomment after EKS is working)
# module "ecr" {
#   source = "../../modules/ecr"
#
#   project         = var.project
#   environment     = var.environment
#   service_names   = var.service_names
#   tag_mutability  = "IMMUTABLE"
#
#   tags = {}
# }

# Import RDS module (uncomment after VPC is working)
# module "rds" {
#   source = "../../modules/rds"
#
#   project      = var.project
#   environment  = var.environment
#   vpc_id       = module.vpc.vpc_id
#   subnet_ids   = module.vpc.subnet_ids
#   eks_node_security_group_id = module.eks.node_security_group_id
#
#   db_instance_class   = var.db_instance_class
#   db_allocated_storage = var.db_allocated_storage
#   db_name             = var.db_name
#
#   tags = {}
# }

# Import DNS module (uncomment after EKS is working)
# module "dns" {
#   source = "../../modules/dns"
#
#   project      = var.project
#   environment  = var.environment
#   domain_name  = var.domain_name
#   zone_id      = var.zone_id
#
#   tags = {}
# }

# Import Secrets module (uncomment after EKS is working)
# module "secrets" {
#   source = "../../modules/secrets"
#
#   project      = var.project
#   environment  = var.environment
#
#   openai_api_key = var.openai_api_key
#
#   tags = {}
# }
