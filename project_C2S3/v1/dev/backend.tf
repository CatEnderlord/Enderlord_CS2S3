terraform {
  backend "s3" {
    bucket         = "innovatech-costi-dev-2025-terraform-state"
    key            = "v1/dev/terraform.tfstate"
    region         = "eu-central-1"
    encrypt        = true
    dynamodb_table = "innovatech-costi-dev-2025-terraform-locks"
  }
}
