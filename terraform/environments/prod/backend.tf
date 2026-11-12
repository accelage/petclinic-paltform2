terraform {
  backend "s3" {
    bucket         = "petclinic-terraform-state-${var.aws_account_id}"
    key            = "petclinic/prod/terraform.tfstate"
    region         = var.aws_region
    encrypt        = true
    dynamodb_table = "petclinic-terraform-locks"
  }
}