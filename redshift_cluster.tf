# Suffix to avoid Secrets Manager name conflicts
resource "random_id" "secrets_suffix" {
  byte_length = 4
}

# Store Redshift Credentials
resource "aws_secretsmanager_secret" "redshift_secret" {
  name                    = "redshift-credential-${local.unique_postfix}-${random_id.secrets_suffix.hex}"
  force_overwrite_replica_secret = true
  
  tags = {
    Name = "redshift-secret-${local.unique_postfix}"
  }
}

resource "aws_secretsmanager_secret_version" "redshift_secret_version" {
  secret_id     = aws_secretsmanager_secret.redshift_secret.id
  secret_string = jsonencode({
    username = var.master_username
    password = var.master_password
  })
}

# IAM Role for Redshift to Access S3
resource "aws_iam_role" "redshift_role" {
  name = "RedshiftS3AccessRole-${local.unique_postfix}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = { Service = "redshift.amazonaws.com" }
      Action = "sts:AssumeRole"
    }]
  })
}

# Attach AmazonS3ReadOnlyAccess Policy
resource "aws_iam_role_policy_attachment" "redshift_s3_access" {
  role       = aws_iam_role.redshift_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3ReadOnlyAccess"
}

# Redshift Subnet Group
resource "aws_redshift_subnet_group" "redshift_subnet_group" {
  name       = "redshift-subnet-group-${local.unique_postfix}"
  description = "Subnet group for Redshift"
  subnet_ids = [aws_subnet.redshift_subnet.id]
  
  tags = {
    Name = "redshift-subnet-group-${local.unique_postfix}"
  }
}

# Redshift Cluster
resource "aws_redshift_cluster" "redshift_cluster" {
  cluster_identifier      = "my-redshift-cluster-${local.unique_postfix}"
  database_name           = var.database_name
  master_username         = var.master_username
  master_password         = var.master_password
  node_type               = "ra3.xlplus"
  number_of_nodes         = 2
  publicly_accessible     = true
  skip_final_snapshot     = true

  iam_roles               = [aws_iam_role.redshift_role.arn]
  vpc_security_group_ids  = [aws_security_group.redshift_sg.id]
  cluster_subnet_group_name = aws_redshift_subnet_group.redshift_subnet_group.name
}

# Output Redshift Endpoint
output "redshift_endpoint" {
  value = aws_redshift_cluster.redshift_cluster.endpoint
}

output "secrets_manager_arn" {
  value = aws_secretsmanager_secret.redshift_secret.arn
}
