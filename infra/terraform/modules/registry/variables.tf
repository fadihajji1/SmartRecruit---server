variable "repositories" {
  type = list(string)
}

variable "keep_images" {
  type    = number
  default = 15
}

variable "force_delete" {
  description = "Allow terraform destroy to delete repositories that still contain images (fine for a lab)."
  type        = bool
  default     = true
}
