# Generate a unique bucket name
resource "aws_s3_bucket" "my_bucket" {
  bucket        = "redshift-etl-${local.unique_postfix}"
  force_destroy = true
  
  tags = {
    Name = "redshift-etl-bucket-${local.unique_postfix}"
  }
}

# Create Python and Data folders in the S3 bucket
resource "aws_s3_object" "python_folder" {
  bucket = aws_s3_bucket.my_bucket.id
  key    = "python/"
}

resource "aws_s3_object" "data_folder" {
  bucket = aws_s3_bucket.my_bucket.id
  key    = "data/"
}

# Upload all files from local python/ to S3 python/ folder
resource "aws_s3_object" "upload_python_files" {
  for_each = fileset("${path.module}/python", "**") # Grabs all files inside python/

  bucket       = aws_s3_bucket.my_bucket.id
  key          = "python/${each.value}" # Upload to S3 folder
  source       = "${path.module}/python/${each.value}" # Local source file
  etag         = filemd5("${path.module}/python/${each.value}") # Track changes
}

# Upload all files from local data/ to S3 data/ folder
resource "aws_s3_object" "upload_data_files" {
  for_each = fileset("${path.module}/data", "**") # Grabs all files inside data/

  bucket       = aws_s3_bucket.my_bucket.id
  key          = "data/${each.value}" # Upload to S3 folder
  source       = "${path.module}/data/${each.value}" # Local source file
  etag         = filemd5("${path.module}/data/${each.value}") # Track changes
}

# Output S3 bucket name
output "s3_bucket_name" {
  value = aws_s3_bucket.my_bucket.bucket
}

# Output S3 URL
output "s3_bucket_url" {
  value = "s3://${aws_s3_bucket.my_bucket.id}/"
}
