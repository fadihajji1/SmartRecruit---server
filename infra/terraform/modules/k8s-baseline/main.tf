# Namespaces and defaults created with the Terraform kubernetes provider (Lab 5, part 3), before any Helm release.
resource "kubernetes_namespace_v1" "smartrecruit" {
  metadata {
    name = "smartrecruit"
    labels = {
      "app.kubernetes.io/part-of"          = "smartrecruit"
      "pod-security.kubernetes.io/enforce" = "baseline"
      "pod-security.kubernetes.io/warn"    = "restricted"
    }
  }
}

resource "kubernetes_namespace_v1" "logging" {
  metadata {
    name = "logging"
    labels = {
      "app.kubernetes.io/part-of" = "smartrecruit-logging"
      # Filebeat reads the node's log files (hostPath) and runs as root
      "pod-security.kubernetes.io/enforce" = "privileged"
    }
  }
}

# default requests/limits for any container that does not declare its own
resource "kubernetes_limit_range_v1" "defaults" {
  for_each = toset([kubernetes_namespace_v1.smartrecruit.metadata[0].name, kubernetes_namespace_v1.logging.metadata[0].name])
  metadata {
    name      = "defaults"
    namespace = each.value
  }
  spec {
    limit {
      type = "Container"
      default_request = {
        cpu    = "50m"
        memory = "128Mi"
      }
      default = {
        memory = "512Mi"
      }
    }
  }
}
