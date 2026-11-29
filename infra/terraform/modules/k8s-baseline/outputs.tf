output "namespaces" {
  value = [kubernetes_namespace_v1.smartrecruit.metadata[0].name, kubernetes_namespace_v1.logging.metadata[0].name]
}
