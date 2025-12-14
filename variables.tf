#Jaume Morte Dominguez
variable "project_name" {
  description = "Nombre base para etiquetar y nombrar recursos"
  type        = string
  default     = "mortejaume-pt1-6"
}

variable "region" {
  description = "Región AWS"
  type        = string
  default     = "us-east-1"
}

variable "vpc_cidr" {
  description = "CIDR del VPC"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR de la subred pública"
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_instance_count" {
  description = "Número de instancias privadas y subredes privadas"
  type        = number
  default     = 2
}

variable "instance_type_bastion" {
  description = "Tipo de instancia EC2 para el bastión"
  type        = string
  default     = "t3.micro"
}

variable "instance_type_private" {
  description = "Tipo de instancia EC2 para las privadas"
  type        = string
  default     = "t3.micro"
}

variable "allowed_ip" {
  description = "Tu IP pública para permitir SSH al bastión (formato x.x.x.x/32)"
  type        = string
}

variable "aws_profile" {
  description = "Perfil de credenciales AWS (~/.aws/credentials)"
  type        = string
  default     = "default"
}

variable "ssh_key_algorithm" {
  description = "Algoritmo de las claves SSH (TLS)"
  type        = string
  default     = "RSA"
}

variable "ssh_key_rsa_bits" {
  description = "Bits para RSA"
  type        = number
  default     = 4096
}

variable "ami_id" {
  description = "AMI para instancias (por defecto Amazon Linux 2 en us-east-1)"
  type        = string
  default     = "ami-0341d95f75f311023"
}

variable "s3_bucket_name" {
  description = "Nombre del bucket S3 para guardar claves públicas"
  type        = string
  default     = "asix2opt-pt1-6-keys"
}