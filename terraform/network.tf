# Subnet dedicada da observabilidade: fora das subnets do prod, então nenhuma EC2 de lá pega o IP fixo
resource "aws_subnet" "observability" {
  vpc_id            = data.aws_vpc.main.id
  cidr_block        = var.subnet_cidr
  availability_zone = "${var.aws_region}${var.subnet_availability_zone}"

  tags = {
    Name = "observability_subnet-StockFlow-vpc-${var.aws_region}${var.subnet_availability_zone}"
  }
}

# Sai pela NAT do prod (imagens Docker, S3, CloudWatch)
resource "aws_route_table_association" "observability" {
  subnet_id      = aws_subnet.observability.id
  route_table_id = data.aws_route_table.private.id
}

# Mesmo desenho das NACLs do prod: o filtro fino por origem fica no SG (observability-sg)
resource "aws_network_acl" "observability" {
  vpc_id     = data.aws_vpc.main.id
  subnet_ids = [aws_subnet.observability.id]

  # SSH só da bastion
  ingress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "${data.aws_instance.bastion.private_ip}/32"
    from_port  = 22
    to_port    = 22
  }

  # Portas dos serviços (Grafana via ALB, OTLP, Pyroscope, Loki, Faro) e retorno da NAT/S3: todas acima de 1024
  ingress {
    rule_no    = 110
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  egress {
    rule_no    = 100
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 80
    to_port    = 80
  }

  egress {
    rule_no    = 105
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 443
    to_port    = 443
  }

  # Respostas para a bastion (SSH), o ALB e as EC2 do prod
  egress {
    rule_no    = 120
    protocol   = "tcp"
    action     = "allow"
    cidr_block = "0.0.0.0/0"
    from_port  = 1024
    to_port    = 65535
  }

  tags = {
    Name = "observability-nacl"
  }
}
