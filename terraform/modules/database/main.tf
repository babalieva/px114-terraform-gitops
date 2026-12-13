variable "name" {
  type = string # projectx-dev, projectx-staging or projectx-prod
}

variable "vpc_id" {
  type = string
}

# Private subnets in two zones (RDS needs at least two)
variable "subnet_ids" {
  type = list(string)
}

# The EKS cluster security group: the nodes use it, so pods connect from it
variable "client_security_group_id" {
  type = string
}

resource "aws_db_subnet_group" "this" {
  name       = var.name
  subnet_ids = var.subnet_ids
}

# The database's door: only PostgreSQL, only from the EKS nodes
resource "aws_security_group" "db" {
  name        = "${var.name}-database"
  description = "PostgreSQL, reachable only from the EKS nodes"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "from_eks" {
  security_group_id            = aws_security_group.db.id
  referenced_security_group_id = var.client_security_group_id
  ip_protocol                  = "tcp"
  from_port                    = 5432
  to_port                      = 5432
  description                  = "PostgreSQL from EKS nodes"
}

resource "aws_db_instance" "this" {
  identifier     = "${var.name}-database"
  engine         = "postgres"
  engine_version = "17"
  instance_class = "db.t4g.micro"

  allocated_storage = 20
  storage_type      = "gp3"
  storage_encrypted = true

  # Same names the app's values files already use
  db_name  = "projectx_opening_demo"
  username = "projectx_opening"

  # AWS creates the password and keeps it in Secrets Manager.
  # It is never in this code or in the Terraform state.
  manage_master_user_password = true

  db_subnet_group_name   = aws_db_subnet_group.this.name
  vpc_security_group_ids = [aws_security_group.db.id]
  publicly_accessible    = false
  multi_az               = false

  backup_retention_period = 1
  skip_final_snapshot     = true # lab: teardown leaves no snapshot behind
  deletion_protection     = false
  apply_immediately       = true
}

output "address" {
  value = aws_db_instance.this.address
}

output "password_secret_arn" {
  value = aws_db_instance.this.master_user_secret[0].secret_arn
}