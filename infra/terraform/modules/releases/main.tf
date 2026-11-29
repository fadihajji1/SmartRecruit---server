# Private bucket used by the release mechanism and the backups:
#   bootstrap/  server scripts (uploaded by Terraform)      bundles/  charts + deploy.sh per release
#   release/    backend and frontend tags to deploy          status/   result of each deployment
#   backups/    nightly PostgreSQL dumps (expire after N days)
resource "aws_s3_bucket" "this" {
  bucket        = var.bucket
  force_destroy = var.force_destroy
}

resource "aws_s3_bucket_server_side_encryption_configuration" "this" {
  bucket = aws_s3_bucket.this.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_public_access_block" "this" {
  bucket                  = aws_s3_bucket.this.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_lifecycle_configuration" "this" {
  bucket = aws_s3_bucket.this.id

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
  bucket   = aws_s3_bucket.this.id
  key      = "bootstrap/${each.key}"
  source   = each.value
  etag     = filemd5(each.value)
}
