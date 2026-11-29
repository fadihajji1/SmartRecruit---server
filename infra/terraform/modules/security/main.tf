# cluster: all traffic between the nodes (k3s API, kubelet, flannel VXLAN).
# web: HTTP and HTTPS from anywhere (server node only).
# admin: SSH and the Kubernetes API, only from the administrators' addresses.
resource "aws_security_group" "cluster" {
  name        = "${var.name}-cluster"
  description = "SmartRecruit nodes talking to each other"
  vpc_id      = var.vpc_id

  ingress {
    description = "all traffic between cluster nodes"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    self        = true
  }

  egress {
    description = "outbound internet (images, packages, Let's Encrypt, AWS APIs)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.name}-cluster"
  }
}

resource "aws_security_group" "web" {
  name        = "${var.name}-web"
  description = "Public HTTP and HTTPS"
  vpc_id      = var.vpc_id

  ingress {
    description = "HTTP (Let's Encrypt challenge, redirect to HTTPS)"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "HTTPS"
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.name}-web"
  }
}

resource "aws_security_group" "admin" {
  name        = "${var.name}-admin"
  description = "SSH and Kubernetes API for administrators only"
  vpc_id      = var.vpc_id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = var.admin_cidrs
  }

  ingress {
    description = "Kubernetes API (kubectl, helm, terraform)"
    from_port   = 6443
    to_port     = 6443
    protocol    = "tcp"
    cidr_blocks = var.admin_cidrs
  }

  tags = {
    Name = "${var.name}-admin"
  }
}
