# Random secrets, generated once and kept in SSM Parameter Store (encrypted SecureString).
# They survive a cluster rebuild; the server reads them at each deployment (infra/aws/server/smartrecruit-secrets.sh).
resource "random_password" "jwt" {
  length  = 64
  special = false
}

resource "random_password" "postgres" {
  length  = 32
  special = false
}

resource "random_password" "admin" {
  length           = 20
  special          = true
  override_special = "@#%+="
  min_upper        = 2
  min_lower        = 2
  min_numeric      = 2
  min_special      = 2
}

resource "random_password" "minio" {
  length  = 32
  special = false
}

resource "random_password" "kibana" {
  length  = 24
  special = false
}

resource "random_password" "cv_ml_api_key" {
  length  = 48
  special = false
}

locals {
  names = ["jwt-secret", "postgres-password", "admin-password", "minio-root-user", "minio-root-password", "cv-ml-api-key", "kibana-password"]
  values = {
    "jwt-secret"          = random_password.jwt.result
    "postgres-password"   = random_password.postgres.result
    "admin-password"      = random_password.admin.result
    "minio-root-user"     = "smartrecruit"
    "minio-root-password" = random_password.minio.result
    "cv-ml-api-key"       = random_password.cv_ml_api_key.result
    "kibana-password"     = random_password.kibana.result
  }
}

resource "aws_ssm_parameter" "this" {
  for_each = toset(local.names)
  name     = "${var.prefix}/${each.key}"
  type     = "SecureString"
  value    = local.values[each.key]
}
