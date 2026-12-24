locals {
  availability_zones = slice(data.aws_availability_zones.available.names, 0, 2)

  public_subnets = {
    for index, az in local.availability_zones : "az${index + 1}" => {
      availability_zone = az
      cidr_block        = var.public_subnet_cidr_blocks[index]
    }
  }

  private_subnets = {
    for index, az in local.availability_zones : "az${index + 1}" => {
      availability_zone = az
      cidr_block        = var.private_subnet_cidr_blocks[index]
    }
  }
}