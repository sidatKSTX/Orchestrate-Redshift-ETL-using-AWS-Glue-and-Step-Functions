provider "aws" {
  region = var.region
}

# Create VPC
resource "aws_vpc" "redshift_vpc" {
  cidr_block = "10.0.0.0/16"
  enable_dns_support = true
  enable_dns_hostnames = true
  
  tags = {
    Name = "redshift-vpc-${local.unique_postfix}"
  }
}

# Create a subnet for Redshift
resource "aws_subnet" "redshift_subnet" {
  vpc_id                  = aws_vpc.redshift_vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${var.region}a"
  map_public_ip_on_launch = true
  
  tags = {
    Name = "redshift-subnet-${local.unique_postfix}"
  }
}

# Security Group for Redshift
resource "aws_security_group" "redshift_sg" {
  name   = "redshift-sg-${local.unique_postfix}"
  vpc_id = aws_vpc.redshift_vpc.id

  ingress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]  # Open to all (not recommended for production)
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Create an Internet Gateway
resource "aws_internet_gateway" "redshift_igw" {
  vpc_id = aws_vpc.redshift_vpc.id
  
  tags = {
    Name = "redshift-igw-${local.unique_postfix}"
  }
}

# Attach IGW to the VPC's main route table
resource "aws_route" "redshift_internet_route" {
  route_table_id         = aws_vpc.redshift_vpc.main_route_table_id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.redshift_igw.id
}

resource "aws_vpc_endpoint" "s3_endpoint" {
  vpc_id             = aws_vpc.redshift_vpc.id
  service_name       = "com.amazonaws.${var.region}.s3"
  route_table_ids    = [aws_vpc.redshift_vpc.main_route_table_id]
  
  tags = {
    Name = "s3-endpoint-${local.unique_postfix}"
  }
}

