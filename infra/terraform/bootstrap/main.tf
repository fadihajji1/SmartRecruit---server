# Remote state for every other stack (Lab 5, part 5 - the next step after a shared local state file):
# an S3 bucket (versioned, encrypted, private) and a DynamoDB table for state locking.
# This stack keeps its own small state locally (bootstrap/terraform.tfstate, never committed).
terraform {
  # path set by scripts/tf.ps1: one state file per AWS account
  backend "local" {}
  required_version = ">= 1.6"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.70, < 7.0"
    }
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project   = "smartrecruit"
      ManagedBy = "terraform"
      Stack     = "bootstrap"
    }
  }
}

variable "region" {
  type    = string
  default = "us-east-1"
}

data "aws_caller_identity" "current" {}

locals {
  state_bucket = "smartrecruit-tfstate-${data.aws_caller_identity.current.account_id}"
  lock_table   = "smartrecruit-tf-locks"
}

# The Learner Lab organization policy denies s3:GetBucketObjectLockConfiguration, which the aws_s3_bucket resource
# always calls when it reads a bucket. The bucket is therefore created with the AWS CLI (idempotent, never deleted by
# terraform destroy); its settings below are ordinary Terraform resources.
resource "terraform_data" "state_bucket" {
  input = local.state_bucket
  provisioner "local-exec" {
    command = "aws s3api head-bucket --bucket ${self.input} || aws s3api create-bucket --bucket ${self.input} --region us-east-1"
  }
}

resource "aws_s3_bucket_versioning" "state" {
  bucket = terraform_data.state_bucket.output
  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "state" {
  bucket = terraform_data.state_bucket.output
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = terraform_data.state_bucket.output
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_dynamodb_table" "locks" {
  name         = local.lock_table
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }
}

output "state_bucket" {
  value = terraform_data.state_bucket.output
}

output "lock_table" {
  value = aws_dynamodb_table.locks.name
}
