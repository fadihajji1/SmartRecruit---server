# One EC2 node of the k3s cluster (Lab 5, part 4: a module used twice, for the server and the agent).
resource "aws_instance" "this" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = var.security_group_ids
  key_name               = var.key_name
  iam_instance_profile   = var.instance_profile
  user_data_base64       = var.user_data_base64

  # IMDSv2 only; hop limit 2 so pods (one network hop further) can use the node role, e.g. the backup job
  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size           = var.root_volume_gb
    volume_type           = "gp3"
    encrypted             = true
    delete_on_termination = true
  }

  tags = merge(var.tags, {
    Name = var.name
  })

  lifecycle {
    # never replace a running node (and its data) because a newer AMI or an edited bootstrap script exists
    ignore_changes = [ami, user_data, user_data_base64]
  }
}
