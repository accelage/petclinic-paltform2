# DB Subnet Group
resource "aws_db_subnet_group" "main" {
  name        = "petclinic-${var.environment}-db-subnet-group"
  description = "DB subnet group for petclinic ${var.environment}"
  subnet_ids  = var.subnet_ids

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-db-subnet-group"
    }
  )
}

# DB Parameter Group (character set utf8mb4)
resource "aws_db_parameter_group" "mysql8" {
  name   = "petclinic-${var.environment}-mysql8-params"
  family = "mysql8.0"

  parameter {
    name  = "character_set_server"
    value = "utf8mb4"
  }

  parameter {
    name  = "collation_server"
    value = "utf8mb4_unicode_ci"
  }

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-mysql8-params"
    }
  )
}

# Random Master Password Generation (PETPLAT-23)
resource "random_password" "master" {
  length           = 20
  special          = true
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

# AWS Secrets Manager Secret for RDS Credentials (PETPLAT-23)
resource "aws_secretsmanager_secret" "rds_credentials" {
  name                    = "petclinic/${var.environment}/rds-credentials"
  recovery_window_in_days = 0

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-rds-credentials"
    }
  )
}

resource "aws_secretsmanager_secret_version" "rds_credentials" {
  secret_id = aws_secretsmanager_secret.rds_credentials.id
  secret_string = jsonencode({
    username = "petclinic"
    password = random_password.master.result
  })
}

# RDS MySQL Instance (PETPLAT-22)
resource "aws_db_instance" "mysql" {
  identifier                 = "petclinic-${var.environment}-mysql"
  engine                     = "mysql"
  engine_version             = "8.0"
  instance_class             = var.instance_class
  allocated_storage          = var.allocated_storage
  max_allocated_storage      = var.max_allocated_storage
  storage_type               = "gp2"
  storage_encrypted          = true
  db_name                    = "petclinic"
  username                   = "petclinic"
  password                   = random_password.master.result
  db_subnet_group_name       = aws_db_subnet_group.main.name
  vpc_security_group_ids     = [var.security_group_id]
  parameter_group_name       = aws_db_parameter_group.mysql8.name
  multi_az                   = var.multi_az
  backup_retention_period    = var.backup_retention_period
  skip_final_snapshot        = var.skip_final_snapshot
  deletion_protection        = var.deletion_protection
  auto_minor_version_upgrade = true

  tags = merge(
    var.tags,
    {
      Name = "petclinic-${var.environment}-mysql"
    }
  )
}
