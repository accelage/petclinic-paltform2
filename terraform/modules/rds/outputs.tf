output "endpoint" {
  description = "RDS instance endpoint hostname"
  value       = aws_db_instance.mysql.endpoint
}

output "port" {
  description = "RDS port"
  value       = aws_db_instance.mysql.port
}

output "db_instance_id" {
  description = "RDS instance ID"
  value       = aws_db_instance.mysql.id
}

output "secret_arn" {
  description = "Secrets Manager secret ARN for RDS credentials"
  value       = aws_secretsmanager_secret.rds_credentials.arn
  sensitive   = true
}
