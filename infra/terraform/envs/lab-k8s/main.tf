variable "kubeconfig_path" {
  description = "Written by scripts/kubeconfig.ps1"
  type        = string
  default     = "~/.kube/smartrecruit-lab.yaml"
}

provider "kubernetes" {
  config_path = pathexpand(var.kubeconfig_path)
}

module "baseline" {
  source = "../../modules/k8s-baseline"
}

output "namespaces" {
  value = module.baseline.namespaces
}
