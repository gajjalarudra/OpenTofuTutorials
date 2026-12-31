resource "aws_vpc" "DevOps_VPC" {
  cidr_block = var.vpc_cidr_block
  tags = {
    Name = "DevOps_VPC"
  }
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.DevOps_VPC.id
  for_each                = local.public_subnets
  availability_zone       = each.value.availability_zone
  cidr_block              = each.value.cidr_block
  map_public_ip_on_launch = true
}

resource "aws_subnet" "private" {
  vpc_id            = aws_vpc.DevOps_VPC.id
  for_each          = local.private_subnets
  availability_zone = each.value.availability_zone
  cidr_block        = each.value.cidr_block
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.DevOps_VPC.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.DevOps_IGW.id
  }
}

resource "aws_internet_gateway" "DevOps_IGW" {
  vpc_id = aws_vpc.DevOps_VPC.id

  tags = {
    Name = "DevOps_IGW"
  }
}

resource "aws_route_table_association" "public" {
  for_each = local.public_subnets

  subnet_id      = aws_subnet.public[each.key].id
  route_table_id = aws_route_table.public.id
}

resource "aws_eip" "nat" {
  domain = "vpc"

  tags = {
    Name = "DevOps_NAT_EIP"
  }
}

resource "aws_nat_gateway" "DevOps_NAT" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public["az1"].id

  tags = {
    Name = "DevOps_NAT"
  }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.DevOps_VPC.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.DevOps_NAT.id
  }
}

resource "aws_route_table_association" "private" {
  for_each = local.private_subnets

  subnet_id      = aws_subnet.private[each.key].id
  route_table_id = aws_route_table.private.id
}

resource "aws_security_group" "web_sg" {
  name        = "DevOps_Web_SG"
  description = "Security group for web server"
  vpc_id      = aws_vpc.DevOps_VPC.id

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "web_server" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public["az1"].id
  vpc_security_group_ids = [aws_security_group.web_sg.id]

  tags = {
    Name = "DevOps_Web_Instance"
  }
}

# moved {
#   from = aws_instance.web
#   to   = aws_instance.web_server
# }