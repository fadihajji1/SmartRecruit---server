variable "bucket" {
  type = string
}

variable "backup_retention_days" {
  type    = number
  default = 14
}

variable "force_destroy" {
  description = "Let terraform destroy delete a bucket that still contains files (backups included)."
  type        = bool
  default     = false
}

variable "server_scripts" {
  description = "Map of file name on the server => local path of the script."
  type        = map(string)
  default     = {}
}
