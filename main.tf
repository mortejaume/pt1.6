#Jaume Morte Dominguez
locals {
  tags = {
    Project = var.project_name
    Owner   = "ASIX2"
    Module  = "OPT-Cloud-PT1.6"
  }
}

# AZs disponibles (para rotacion de subredes/instancias)
data "aws_availability_zones" "available" {
  state = "available"
}

# VPC
resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true
  tags = merge(local.tags, { Name = "${var.project_name}-vpc" })
}

# Internet Gateway (IGW)
resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags   = merge(local.tags, { Name = "${var.project_name}-igw" })
}

# Subred publica (para bastion y NAT GW)
resource "aws_subnet" "public_a" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = data.aws_availability_zones.available.names[0]
  map_public_ip_on_launch = true
  tags = merge(local.tags, { Name = "${var.project_name}-public-a" })
}

# Tabla de rutas publica
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  tags   = merge(local.tags, { Name = "${var.project_name}-rt-public" })
}

resource "aws_route" "public_igw" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.igw.id
}

resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.public_a.id
  route_table_id = aws_route_table.public.id
}

# EIP para NAT Gateway
resource "aws_eip" "nat_eip" {
  domain = "vpc"
  tags   = merge(local.tags, { Name = "${var.project_name}-eip-nat" })
}

# NAT Gateway en subred publica
resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat_eip.id
  subnet_id     = aws_subnet.public_a.id
  tags          = merge(local.tags, { Name = "${var.project_name}-natgw" })
  depends_on    = [aws_internet_gateway.igw]
}

# Subredes privadas (N) con rotacion de AZs y CIDRs generados
resource "aws_subnet" "private" {
  count = var.private_instance_count
  vpc_id            = aws_vpc.main.id
  cidr_block        = cidrsubnet(var.vpc_cidr, 8, count.index + 2) # 10.0.2.0/24, 10.0.3.0/24, ...
  availability_zone = element(data.aws_availability_zones.available.names, count.index % length(data.aws_availability_zones.available.names))
  tags = merge(local.tags, { Name = "${var.project_name}-private-${count.index + 1}" })
}

# Tablas de rutas privadas y asociaciones (cada subred privada -> NAT GW)
resource "aws_route_table" "private" {
  count  = var.private_instance_count
  vpc_id = aws_vpc.main.id
  tags   = merge(local.tags, { Name = "${var.project_name}-rt-private-${count.index + 1}" })
}

resource "aws_route" "private_nat" {
  count                  = var.private_instance_count
  route_table_id         = aws_route_table.private[count.index].id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.nat.id
}

resource "aws_route_table_association" "private_assoc" {
  count          = var.private_instance_count
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private[count.index].id
}

# Security Group del bastion
resource "aws_security_group" "bastion_sg" {
  name        = "${var.project_name}-bastion-sg"
  description = "Permite SSH desde tu IP y salida hacia privadas"
  vpc_id      = aws_vpc.main.id

  ingress {
    description = "SSH desde tu IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ip]
  }

  egress {
    description = "Salida a cualquier destino para ProxyJump y updates"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${var.project_name}-bastion-sg" })
}

# Security Group de privadas (solo SSH desde bastion o entre privadas)
resource "aws_security_group" "private_sg" {
  name        = "${var.project_name}-private-sg"
  description = "SSH solo desde bastion SG y entre privadas"
  vpc_id      = aws_vpc.main.id

  ingress {
    description     = "SSH desde bastion SG"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.bastion_sg.id]
  }

  ingress {
    description = "SSH entre privadas mismo SG"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    self        = true
  }

  egress {
    description = "Salida a Internet via NAT"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, { Name = "${var.project_name}-private-sg" })
}

# Clave SSH bastion (TLS + key pair AWS)
resource "tls_private_key" "bastion" {
  algorithm = var.ssh_key_algorithm
  rsa_bits  = var.ssh_key_algorithm == "RSA" ? var.ssh_key_rsa_bits : null
}

resource "aws_key_pair" "bastion_kp" {
  key_name   = "${var.project_name}-bastion-kp"
  public_key = tls_private_key.bastion.public_key_openssh
  tags       = merge(local.tags, { Name = "${var.project_name}-bastion-kp" })
}

# Bastion Host EC2
resource "aws_instance" "bastion" {
  ami                    = var.ami_id
  instance_type          = var.instance_type_bastion
  subnet_id              = aws_subnet.public_a.id
  vpc_security_group_ids = [aws_security_group.bastion_sg.id]
  key_name               = aws_key_pair.bastion_kp.key_name

  tags = merge(local.tags, { Name = "${var.project_name}-bastion" })

  user_data = <<-EOT
              #!/bin/bash
              yum update -y || apt-get update -y
              EOT
}

# EIP para el bastion y asociacion
resource "aws_eip" "bastion_eip" {
  domain = "vpc"
  tags   = merge(local.tags, { Name = "${var.project_name}-eip-bastion" })
}

resource "aws_eip_association" "bastion_assoc" {
  instance_id   = aws_instance.bastion.id
  allocation_id = aws_eip.bastion_eip.id
}

# Claves SSH para N instancias privadas
resource "tls_private_key" "private" {
  count     = var.private_instance_count
  algorithm = var.ssh_key_algorithm
  rsa_bits  = var.ssh_key_algorithm == "RSA" ? var.ssh_key_rsa_bits : null
}

resource "aws_key_pair" "private_kp" {
  count      = var.private_instance_count
  key_name   = "${var.project_name}-private-kp-${count.index + 1}"
  public_key = tls_private_key.private[count.index].public_key_openssh
  tags       = merge(local.tags, { Name = "${var.project_name}-private-kp-${count.index + 1}" })
}

# Instancias privadas (N), una por subred privada
resource "aws_instance" "private" {
  count                  = var.private_instance_count
  ami                    = var.ami_id
  instance_type          = var.instance_type_private
  subnet_id              = aws_subnet.private[count.index].id
  vpc_security_group_ids = [aws_security_group.private_sg.id]
  key_name               = aws_key_pair.private_kp[count.index].key_name

  tags = merge(local.tags, { Name = "${var.project_name}-private-${count.index + 1}" })

  associate_public_ip_address = false

  user_data = <<-EOT
              #!/bin/bash
              yum update -y || apt-get update -y
              EOT
}

# S3 bucket para almacenar .pub (privado)
resource "aws_s3_bucket" "keys" {
  bucket = var.s3_bucket_name
  tags   = merge(local.tags, { Name = "${var.project_name}-keys-bucket" })
}

resource "aws_s3_bucket_ownership_controls" "keys_own" {
  bucket = aws_s3_bucket.keys.id
  rule {
    object_ownership = "BucketOwnerPreferred"
  }
}

resource "aws_s3_bucket_acl" "keys_acl" {
  bucket     = aws_s3_bucket.keys.id
  acl        = "private"
  depends_on = [aws_s3_bucket_ownership_controls.keys_own]
}

# Cargar claves publicas al bucket
resource "aws_s3_object" "bastion_pub" {
  bucket  = aws_s3_bucket.keys.id
  key     = "bastion.pub"
  content = tls_private_key.bastion.public_key_openssh
  acl     = "private"
}

resource "aws_s3_object" "private_pub" {
  count   = var.private_instance_count
  bucket  = aws_s3_bucket.keys.id
  key     = "private-${count.index + 1}.pub"
  content = tls_private_key.private[count.index].public_key_openssh
  acl     = "private"
}

# Guardar localmente las claves privadas (.pem)
resource "local_file" "bastion_pem" {
  filename        = "${path.module}/bastion.pem"
  content         = tls_private_key.bastion.private_key_pem
  file_permission = "0600"
}

resource "local_file" "private_pem" {
  count           = var.private_instance_count
  filename        = "${path.module}/private-${count.index + 1}.pem"
  content         = tls_private_key.private[count.index].private_key_pem
  file_permission = "0600"
}

# Generar configuracion SSH (ProxyJump) dinamica
locals {
  ssh_config = templatefile("${path.module}/ssh_config.tpl", {
    bastion_host  = aws_eip.bastion_eip.public_ip
    bastion_user  = "ec2-user"
    bastion_key   = "${path.module}/bastion.pem"
    private_hosts = [
      for i in range(var.private_instance_count) :
      {
        name = "private-${i + 1}"
        user = "ec2-user"
        key  = "${path.module}/private-${i + 1}.pem"
        ip   = aws_instance.private[i].private_ip
      }
    ]
  })
}

resource "local_file" "ssh_config_text" {
  filename        = "${path.module}/ssh_config_per_connect.txt"
  content         = local.ssh_config
  file_permission = "0644"
}