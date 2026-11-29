# SmartRecruit on AWS Academy Learner Lab: a 2-node k3s cluster.
#   server (t3.large): Kubernetes control plane, Traefik, cert-manager, the SmartRecruit services and data stores
#   agent  (t3.large): the ELK logging stack and overflow pods
provider "aws" {
  region = var.region
  default_tags {
    tags = {
      Project     = "smartrecruit"
      Environment = var.environment
      ManagedBy   = "terraform"
    }
  }
}

data "aws_caller_identity" "current" {}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical
  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }
  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

locals {
  name            = "smartrecruit-${var.environment}"
  account_id      = data.aws_caller_identity.current.account_id
  azs             = slice(data.aws_availability_zones.available.names, 0, 2)
  registry        = "${local.account_id}.dkr.ecr.${var.region}.amazonaws.com"
  releases_bucket = "smartrecruit-deploy-${local.account_id}"
  ssm_prefix      = "/smartrecruit/${var.environment}"
  # 3.90.12.34 -> 3-90-12-34.sslip.io (public DNS that always answers with the IP inside the name)
  host = "${replace(aws_eip.server.public_ip, ".", "-")}.sslip.io"
  server_scripts = {
    "deploy.sh"            = "${path.module}/../../../aws/server/deploy.sh"
    "ecr-refresh"          = "${path.module}/../../../aws/server/ecr-refresh.sh"
    "smartrecruit-secrets" = "${path.module}/../../../aws/server/smartrecruit-secrets.sh"
    "smartrecruit-sync"    = "${path.module}/../../../aws/server/smartrecruit-sync.sh"
  }
  repositories = [
    "smartrecruit/identity-service",
    "smartrecruit/recruitment-service",
    "smartrecruit/candidate-ai-service",
    "smartrecruit/subscription-service",
    "smartrecruit/interview-service",
    "smartrecruit/notification-service",
    "smartrecruit/analytics-service",
    "smartrecruit/api-gateway",
    "smartrecruit/frontend",
    "charts/smartrecruit",
  ]
}

module "network" {
  source = "../../modules/network"
  name   = local.name
  azs    = local.azs
}

module "security" {
  source      = "../../modules/security"
  name        = local.name
  vpc_id      = module.network.vpc_id
  admin_cidrs = var.admin_cidrs
}

module "registry" {
  source       = "../../modules/registry"
  repositories = local.repositories
}

module "releases" {
  source                = "../../modules/releases"
  bucket                = local.releases_bucket
  backup_retention_days = var.backup_retention_days
  server_scripts        = local.server_scripts
}

module "secrets" {
  source = "../../modules/secrets"
  prefix = local.ssm_prefix
}

# --- SSH key for the administrators (private key written outside the repository) ---
resource "tls_private_key" "admin" {
  algorithm = "ED25519"
}

resource "aws_key_pair" "admin" {
  key_name   = "${local.name}-admin"
  public_key = tls_private_key.admin.public_key_openssh
}

resource "local_sensitive_file" "admin_key" {
  filename        = pathexpand(var.ssh_private_key_path)
  content         = tls_private_key.admin.private_key_openssh
  file_permission = "0600"
}

# --- cluster join token and fixed public address ---
resource "random_password" "k3s_token" {
  length  = 48
  special = false
}

resource "aws_eip" "server" {
  domain = "vpc"
  tags = {
    Name = "${local.name}-server"
  }
}

data "cloudinit_config" "server" {
  gzip          = true
  base64_encode = true
  part {
    content_type = "text/x-shellscript"
    content = replace(templatefile("${path.module}/../../templates/k3s-server.sh.tftpl", {
      k3s_version          = var.k3s_version
      k3s_token            = random_password.k3s_token.result
      public_ip            = aws_eip.server.public_ip
      host                 = local.host
      region               = var.region
      environment          = var.environment
      releases_bucket      = local.releases_bucket
      registry             = local.registry
      ssm_prefix           = local.ssm_prefix
      helm_version         = var.helm_version
      cert_manager_version = var.cert_manager_version
    }), "\r\n", "\n")
  }
}

module "server" {
  source             = "../../modules/k3s-node"
  name               = "${local.name}-server"
  ami_id             = data.aws_ami.ubuntu.id
  instance_type      = var.server_instance_type
  subnet_id          = module.network.public_subnet_ids[0]
  security_group_ids = [module.security.cluster_sg_id, module.security.web_sg_id, module.security.admin_sg_id]
  key_name           = aws_key_pair.admin.key_name
  instance_profile   = var.instance_profile
  user_data_base64   = data.cloudinit_config.server.rendered
  root_volume_gb     = var.server_root_gb
  tags = {
    Role = "k3s-server"
  }
  # the bootstrap downloads its scripts from the bucket
  depends_on = [module.releases, module.secrets]
}

resource "aws_eip_association" "server" {
  instance_id   = module.server.id
  allocation_id = aws_eip.server.id
}

data "cloudinit_config" "agent" {
  gzip          = true
  base64_encode = true
  part {
    content_type = "text/x-shellscript"
    content = replace(templatefile("${path.module}/../../templates/k3s-agent.sh.tftpl", {
      k3s_version       = var.k3s_version
      k3s_token         = random_password.k3s_token.result
      server_private_ip = module.server.private_ip
    }), "\r\n", "\n")
  }
}

module "agent" {
  source             = "../../modules/k3s-node"
  name               = "${local.name}-agent"
  ami_id             = data.aws_ami.ubuntu.id
  instance_type      = var.agent_instance_type
  subnet_id          = module.network.public_subnet_ids[0]
  security_group_ids = [module.security.cluster_sg_id, module.security.admin_sg_id]
  key_name           = aws_key_pair.admin.key_name
  instance_profile   = var.instance_profile
  user_data_base64   = data.cloudinit_config.agent.rendered
  root_volume_gb     = var.agent_root_gb
  tags = {
    Role = "k3s-agent"
  }
}
