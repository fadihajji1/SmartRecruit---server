variable "name" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "admin_cidrs" {
  description = "Addresses allowed to use SSH and the Kubernetes API, e.g. [\"41.226.10.20/32\"]"
  type        = list(string)
}
