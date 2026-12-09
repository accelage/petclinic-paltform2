terraform {
  backend "s3" {
    bucket         = "petclinic-terraform-state-789071561206"
    key            = "petclinic/dev/terraform.tfstate"
    region         = "eu-north-1"
    encrypt        = true
    dynamodb_table = "petclinic-terraform-locks"
  }
}