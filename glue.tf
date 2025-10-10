# --- Fetch Redshift Cluster Details ---
data "aws_redshift_cluster" "redshift" {
  cluster_identifier = aws_redshift_cluster.redshift_cluster.id
}

# --- Fetch Redshift Credentials from Secrets Manager ---
data "aws_secretsmanager_secret" "redshift_secret" {
  name = aws_secretsmanager_secret.redshift_secret.name
}

data "aws_secretsmanager_secret_version" "redshift_secret_version" {
  secret_id = data.aws_secretsmanager_secret.redshift_secret.id
}

# --- Glue IAM Role ---
resource "aws_iam_role" "glue_role" {
  name = "AWSGlueServiceRole-${local.unique_postfix}"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = { Service = "glue.amazonaws.com" }
      Action = "sts:AssumeRole"
    }]
  })
}

# --- Attach Policies ---
resource "aws_iam_role_policy_attachment" "glue_service_role" {
  role       = aws_iam_role.glue_role.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSGlueServiceRole"
}

resource "aws_iam_role_policy_attachment" "glue_redshift_access" {
  role       = aws_iam_role.glue_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonRedshiftFullAccess"
}

resource "aws_iam_role_policy_attachment" "glue_s3_access" {
  role       = aws_iam_role.glue_role.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonS3FullAccess"
}

resource "aws_iam_role_policy_attachment" "glue_secrets_access" {
  role       = aws_iam_role.glue_role.name
  policy_arn = "arn:aws:iam::aws:policy/SecretsManagerReadWrite"
}

# --- AWS Glue Job ---
resource "aws_glue_job" "redshift_glue_job" {
  name     = "redshift-glue-job-${local.unique_postfix}"
  role_arn = aws_iam_role.glue_role.arn

  command {
    name            = "pythonshell"
    script_location = "s3://${aws_s3_bucket.my_bucket.id}/python/rs_query.py"
    python_version  = "3.9"
  }

  default_arguments = {
    "--db"       = aws_redshift_cluster.redshift_cluster.database_name
    "--user"     = jsondecode(data.aws_secretsmanager_secret_version.redshift_secret_version.secret_string)["username"]
    "--password" = jsondecode(data.aws_secretsmanager_secret_version.redshift_secret_version.secret_string)["password"]
    "--host"     = data.aws_redshift_cluster.redshift.endpoint
    "--port"     = data.aws_redshift_cluster.redshift.port
    "--bucket"   = aws_s3_bucket.my_bucket.id
    "--prefix"   = "data/"
    "--iam_role_arn" = aws_iam_role.redshift_role.arn
    "--additional-python-modules" = "psycopg2-binary==2.9.9"
  }

  timeout      = 15
  glue_version = "3.0"

  depends_on = [aws_s3_bucket.my_bucket]
}

# Outputs
output "glue_job_name" {
  value = aws_glue_job.redshift_glue_job.name
}
