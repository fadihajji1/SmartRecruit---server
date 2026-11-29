# Private bucket used by the release mechanism and the backups:
#   bootstrap/  server scripts (uploaded by Terraform)      bundles/  charts + deploy.sh per release
#   release/    backend and frontend tags to deploy          status/   result of each deployment
#   backups/    nightly PostgreSQL dumps (expire after N days)
# The Learner Lab organization policy denies s3:GetBucketObjectLockConfiguration, which the aws_s3_bucket resource
# always calls when it reads a bucket. The bucket is therefore created with the AWS CLI (idempotent, never deleted by
# terraform destroy); its settings below are ordinary Terraform resources.
resource "terraform_data" "bucket" {
  input = var.bucket
  provisioner "local-exec" {
    command = "aws s3api head-bucket --bucket ${self.input} || aws s3api create-bucket --bucket ${self.input} --region us-east-1"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = terraform_data.bucket.output
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket                  = terraform_data.bucket.output
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = terraform_data.bucket.output

  rule {
    id     = "expire-backups"
    status = "Enabled"
    filter {
      prefix = "backups/"
    }
    expiration {
      days = var.backup_retention_days
    }
  }

  rule {
    id     = "expire-old-bundles"
    status = "Enabled"
    filter {
      prefix = "bundles/"
    }
    expiration {
      days = 60
    }
  }

  rule {
    id     = "expire-status"
    status = "Enabled"
    filter {
      prefix = "status/"
    }
    expiration {
      days = 30
    }
  }
}

# server scripts, downloaded by the node bootstrap at first boot
resource "aws_s3_object" "server_scripts" {
  for_each = var.server_scripts
  bucket   = terraform_data.bucket.output
  key      = "bootstrap/${each.key}"
  source   = each.value
  etag     = filemd5(each.value)
}
