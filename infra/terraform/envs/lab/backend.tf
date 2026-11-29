# Remote state created by infra/terraform/bootstrap. The bucket name contains the account ID, so it is passed
# at init time by scripts/tf.ps1:  terraform init -backend-config="bucket=smartrecruit-tfstate-<account>"
terraform {
  backend "s3" {
    key            = "smartrecruit/lab/terraform.tfstate"
    region         = "us-east-1"
    encrypt        = true
    dynamodb_table = "smartrecruit-tf-locks"
  }
}
