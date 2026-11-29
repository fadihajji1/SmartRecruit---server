variable "name" {
  type = string
}

variable "ami_id" {
  type = string
}

variable "instance_type" {
  type = string
}

variable "subnet_id" {
  type = string
}

variable "security_group_ids" {
  type = list(string)
}

variable "key_name" {
  type = string
}

variable "instance_profile" {
  description = "IAM instance profile. AWS Academy Learner Lab: LabInstanceProfile (custom roles cannot be created)."
  type        = string
}

variable "user_data_base64" {
  type = string
}

variable "root_volume_gb" {
  type    = number
  default = 40
}

variable "tags" {
  type    = map(string)
  default = {}
}
