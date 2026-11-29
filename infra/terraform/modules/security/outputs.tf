output "cluster_sg_id" {
  value = aws_security_group.cluster.id
}

output "web_sg_id" {
  value = aws_security_group.web.id
}

output "admin_sg_id" {
  value = aws_security_group.admin.id
}
