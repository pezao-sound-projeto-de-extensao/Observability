variable "aws_region" {
  type    = string
  default = "us-east-1"
}

variable "private_ip" {
  description = "IP privado fixo da EC2, dentro de subnet_cidr. Contrato com o repo infra: otel_endpoint_ip."
  type        = string
  default     = "10.0.4.10"
}

variable "subnet_cidr" {
  description = "Subnet dedicada da observabilidade, no espaço livre da VPC /21 do prod"
  type        = string
  default     = "10.0.4.0/25"
}

variable "subnet_availability_zone" {
  type    = string
  default = "c"
}

variable "instance_type" {
  description = "t3.medium não comporta ~5,25 GiB de limites; t3.xlarge é negada no lab"
  type        = string
  default     = "t3.large"
}

variable "ami_id" {
  description = "Mesma AMI das EC2 de app (repo infra)"
  type        = string
  default     = "ami-0521cb2d60cfbb1a6"
}

variable "key_name" {
  type    = string
  default = "chave"
}

variable "private_key_path" {
  description = "Chave SSH, relativa à pasta ansible/"
  type        = string
  default     = "../../DevOps/prod/terraform/chave.pem"
}

variable "grafana_admin_password" {
  description = "Senha do admin do Grafana (sem aspas simples)"
  type        = string
  default     = "admin123"
}
