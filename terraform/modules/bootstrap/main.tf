variable "env" {
  type = string
}

variable "account_id" {
  type = string
}

# Terraform's notebook for this account
resource "aws_s3_bucket" "state" {
  bucket = "projectx-${var.env}-tfstate-${var.account_id}"
}

# Keep old copies, so a damaged state can be restored
resource "aws_s3_bucket_versioning" "state" {
  bucket = aws_s3_bucket.state.id

  versioning_configuration {
    status = "Enabled"
  }
}

# Never allow public access
resource "aws_s3_bucket_public_access_block" "state" {
  bucket                  = aws_s3_bucket.state.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

output "state_bucket" {
  value = aws_s3_bucket.state.bucket
}