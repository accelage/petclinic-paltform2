terraform {
  backend "s3" {
    bucket         = "petclinic-terraform-state-${var.aws_account_id}"
    key            = "petclinic/dev/terraform.tfstate"
    region         = var.aws_region
    encrypt        = true
    dynamodb_table = "petclinic-terraform-locks"
  }
}