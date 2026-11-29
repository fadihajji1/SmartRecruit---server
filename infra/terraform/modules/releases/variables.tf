variable "bucket" {
  type = string
}

variable "backup_retention_days" {
  type    = number
  default = 14
}


variable "server_scripts" {
  description = "Map of file name on the server => local path of the script."
  type        = map(string)
  default     = {}
}
