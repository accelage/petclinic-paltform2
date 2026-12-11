# VPC
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-vpc"
    }
  )
}

# Internet Gateway
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-igw"
    }
  )
}

# Public subnets (one per AZ)
resource "aws_subnet" "public" {
  count                   = length(var.availability_zones)
  vpc_id                  = aws_vpc.main.id
  cidr_block              = cidrsubnet(var.vpc_cidr, 8, count.index + 1)
  availability_zone       = var.availability_zones[count.index]
  map_public_ip_on_launch = true

  tags = merge(
    var.tags,
    {
      Name                                                 = "petclinic-${var.environment}-public-${count.index + 1}"
      "kubernetes.io/cluster/petclinic-${var.environment}" = "shared"
      "kubernetes.io/role/elb"                             = "1"
      "karpenter.sh/discovery"                             = "petclinic-${var.environment}"
    }
  )
}

# Route table for public subnets
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-public-rt"
    }
  )
}

# Associate route table with public subnets
resource "aws_route_table_association" "public" {
  count          = length(aws_subnet.public)
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}


# ==============================================================================
# Security Groups (Primary access control boundary for all-public subnet design)
# ==============================================================================

# 1. EKS Cluster Security Group
resource "aws_security_group" "eks_cluster" {
  name        = "petclinic-${var.environment}-cluster-sg"
  description = "EKS cluster control plane security group"
  vpc_id      = aws_vpc.main.id

  egress {
    description = "Allow all outbound traffic from cluster"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-cluster-sg"
    }
  )
}

resource "aws_security_group_rule" "cluster_ingress_node" {
  description              = "Allow worker nodes to communicate with the cluster API server"
  type                     = "ingress"
  from_port                = 443
  to_port                  = 443
  protocol                 = "tcp"
  security_group_id        = aws_security_group.eks_cluster.id
  source_security_group_id = aws_security_group.eks_node.id
}

resource "aws_security_group_rule" "cluster_ingress_alb_ip_target" {
  description              = "Allow ALB to access Pod IPs directly on port 8080 for target-type ip"
  type                     = "ingress"
  from_port                = 8080
  to_port                  = 8080
  protocol                 = "tcp"
  security_group_id        = aws_security_group.eks_cluster.id
  source_security_group_id = aws_security_group.alb.id
}

# 2. EKS Node Security Group
resource "aws_security_group" "eks_node" {
  name        = "petclinic-${var.environment}-node-sg"
  description = "EKS worker node security group"
  vpc_id      = aws_vpc.main.id

  egress {
    description = "Allow all outbound traffic from nodes"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.tags,
    {
      Name                                                 = "petclinic-${var.environment}-node-sg"
      "kubernetes.io/cluster/petclinic-${var.environment}" = "owned"
      "karpenter.sh/discovery"                             = "petclinic-${var.environment}"
    }
  )
}

resource "aws_security_group_rule" "node_ingress_cluster" {
  description              = "Allow cluster control plane to communicate with worker nodes"
  type                     = "ingress"
  from_port                = 0
  to_port                  = 65535
  protocol                 = "-1"
  security_group_id        = aws_security_group.eks_node.id
  source_security_group_id = aws_security_group.eks_cluster.id
}

resource "aws_security_group_rule" "node_ingress_self" {
  description              = "Allow worker nodes to communicate with each other"
  type                     = "ingress"
  from_port                = 0
  to_port                  = 65535
  protocol                 = "-1"
  security_group_id        = aws_security_group.eks_node.id
  source_security_group_id = aws_security_group.eks_node.id
}

resource "aws_security_group_rule" "node_ingress_kubelet" {
  description              = "Allow cluster control plane to communicate with kubelet API"
  type                     = "ingress"
  from_port                = 10250
  to_port                  = 10250
  protocol                 = "tcp"
  security_group_id        = aws_security_group.eks_node.id
  source_security_group_id = aws_security_group.eks_cluster.id
}

resource "aws_security_group_rule" "node_ingress_alb" {
  description              = "Allow ALB to access NodePort services on worker nodes"
  type                     = "ingress"
  from_port                = 30000
  to_port                  = 32767
  protocol                 = "tcp"
  security_group_id        = aws_security_group.eks_node.id
  source_security_group_id = aws_security_group.alb.id
}

resource "aws_security_group_rule" "node_ingress_alb_ip_target" {
  description              = "Allow ALB to access Pod IPs directly on port 8080 for target-type ip"
  type                     = "ingress"
  from_port                = 8080
  to_port                  = 8080
  protocol                 = "tcp"
  security_group_id        = aws_security_group.eks_node.id
  source_security_group_id = aws_security_group.alb.id
}

# 3. RDS Security Group (MySQL port 3306 from EKS nodes only)
resource "aws_security_group" "rds" {
  name        = "petclinic-${var.environment}-rds-sg"
  description = "RDS MySQL security group"
  vpc_id      = aws_vpc.main.id

  egress {
    description = "Allow outbound traffic restricted to VPC CIDR (prevent data exfiltration)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = [var.vpc_cidr]
  }

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-rds-sg"
    }
  )
}

resource "aws_security_group_rule" "rds_ingress_node" {
  description              = "Allow MySQL access from EKS worker nodes only"
  type                     = "ingress"
  from_port                = 3306
  to_port                  = 3306
  protocol                 = "tcp"
  security_group_id        = aws_security_group.rds.id
  source_security_group_id = aws_security_group.eks_node.id
}

resource "aws_security_group_rule" "rds_ingress_cluster" {
  description              = "Allow MySQL access from EKS cluster security group"
  type                     = "ingress"
  from_port                = 3306
  to_port                  = 3306
  protocol                 = "tcp"
  security_group_id        = aws_security_group.rds.id
  source_security_group_id = aws_security_group.eks_cluster.id
}

# 4. ALB Security Group (HTTP/HTTPS from internet)
resource "aws_security_group" "alb" {
  name        = "petclinic-${var.environment}-alb-sg"
  description = "Application Load Balancer security group"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "Allow HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Allow HTTPS from internet"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "Allow all outbound traffic from ALB"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-alb-sg"
    }
  )
}

resource "aws_security_group_rule" "node_ingress_alb_pod_8080" {
  description              = "Allow ALB to access pods on node/pod ENIs on port 8080"
  type                     = "ingress"
  from_port                = 8080
  to_port                  = 8080
  protocol                 = "tcp"
  security_group_id        = "sg-01c517a8a75083753"
  source_security_group_id = "sg-0ad284ac504f11889"
}