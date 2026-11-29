output "server_public_ip" {
  value = aws_eip.server.public_ip
}

output "app_url" {
  value = "https://${local.host}"
}

output "kibana_url" {
  value = "https://kibana.${local.host}"
}

output "host" {
  value = local.host
}

output "ssh_command" {
  value = "ssh -i ${pathexpand(var.ssh_private_key_path)} ubuntu@${aws_eip.server.public_ip}"
}

output "registry" {
  value = local.registry
}

output "releases_bucket" {
  value = module.releases.bucket
}

output "ssm_prefix" {
  value = local.ssm_prefix
}

output "server_instance_id" {
  value = module.server.id
}

output "agent_instance_id" {
  value = module.agent.id
}
