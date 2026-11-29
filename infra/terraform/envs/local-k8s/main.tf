# Same baseline on the local kind cluster (state stays local: it is a throw-away cluster).
terraform {
  required_version = ">= 1.6"
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.30"
    }
  }
}

provider "kubernetes" {
  config_path    = pathexpand("~/.kube/config")
  config_context = "kind-smartrecruit"
}

module "baseline" {
  source = "../../modules/k8s-baseline"
}
