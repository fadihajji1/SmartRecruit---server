variable "region" {
  type    = string
  default = "us-east-1"
}

variable "environment" {
  type    = string
  default = "lab"
}

variable "admin_cidrs" {
  description = "Your public IP as x.x.x.x/32 (scripts/tf.ps1 fills it in from https://checkip.amazonaws.com)."
  type        = list(string)
}

variable "instance_profile" {
  description = "Learner Lab: LabInstanceProfile. Personal account: a profile with SSM, ECR read, S3 read on the bucket, SSM parameters."
  type        = string
  default     = "LabInstanceProfile"
}

variable "server_instance_type" {
  description = "Learner Lab allows up to *.large."
  type        = string
  default     = "t3.large"
}

variable "agent_instance_type" {
  type    = string
  default = "t3.large"
}

variable "server_root_gb" {
  type    = number
  default = 60
}

variable "agent_root_gb" {
  type    = number
  default = 50
}

variable "k3s_version" {
  description = "Pinned k3s release, e.g. v1.33.5+k3s1 (stable channel: https://update.k3s.io/v1-release/channels)."
  type        = string
}

variable "helm_version" {
  description = "Helm used on the server by deploy.sh (same as on the workstation)."
  type        = string
  default     = "v3.16.4"
}

variable "cert_manager_version" {
  description = "Pinned cert-manager chart version, e.g. v1.19.1 (helm search repo jetstack/cert-manager)."
  type        = string
}

variable "ssh_private_key_path" {
  type    = string
  default = "~/.ssh/smartrecruit-lab.pem"
}

variable "backup_retention_days" {
  type    = number
  default = 14
}
