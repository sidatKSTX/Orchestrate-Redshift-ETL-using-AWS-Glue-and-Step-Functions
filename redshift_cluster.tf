# Suffix to avoid Secrets Manager name conflicts
resource "random_id" "secrets_suffix" {
  byte_length = 4
}

# Store Redshift Credentials
resource "aws_secretsmanager_secret" "redshift_secret" {
  name = "redshift-credential-${random_id.secrets_suffix.hex}"
}

resource "aws_secretsmanager_secret_version" "redshift_secret_version" {
  secret_id     = aws_secretsmanager_secret.redshift_secret.id
  secret_string = jsonencode({
    username = "adminuser"
    password = "YourStrongPassword123!"  # Hardcoded password
  })
}

# IAM Role for Redshift to Access S3
resource "aws_iam_role" "redshift_role" {
  name = "RedshiftS3AccessRole"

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
  name       = "redshift-subnet-group"
  description = "Subnet group for Redshift"
  subnet_ids = [aws_subnet.redshift_subnet.id]
}

# Redshift Cluster
resource "aws_redshift_cluster" "redshift_cluster" {
  cluster_identifier      = "my-redshift-cluster"
  database_name           = "mydatabase"
  master_username         = "adminuser"
  master_password         = "YourStrongPassword123!"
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
