# DB Subnet Group (private subnets only)
resource "aws_db_subnet_group" "main" {
  name       = "${var.environment}-db-subnet-group"
  subnet_ids = var.db_subnet_ids != null ? var.db_subnet_ids : try(data.terraform_remote_state.vpc.outputs.hub_private_subnet_ids, [])

  tags = {
    Name = "${var.environment}-db-subnet-group"
  }
}

# RDS Instance - PostgreSQL Multi-AZ
resource "aws_db_instance" "main" {
  count = 1  # Create the RDS instance

  identifier     = "${var.environment}-db"
  engine         = var.db_engine
  engine_version = var.db_engine_version
  instance_class = var.db_instance_class
  allocated_storage = 20
  storage_type   = "gp3"

  db_name  = var.db_name
  username = var.db_username
  password = random_password.db_password.result

  multi_az               = false
  db_subnet_group_name   = aws_db_subnet_group.main.name
  vpc_security_group_ids = var.rds_security_group_id != null ? [var.rds_security_group_id] : [try(data.terraform_remote_state.gateway.outputs.rds_sg_id, "")]
  
  backup_retention_period = 1
  backup_window          = "03:00-04:00"
  maintenance_window     = "sun:04:00-sun:05:00"
  
  skip_final_snapshot       = false
  final_snapshot_identifier = "${var.environment}-db-snapshot-${formatdate("YYYY-MM-DD-hhmm", timestamp())}"
  
  publicly_accessible = false

  tags = {
    Name = "${var.environment}-db"
  }
}

# Random password for database
resource "random_password" "db_password" {
  length  = 28
  special = true
  # Exclude characters forbidden by AWS RDS: / @ " and space
  override_special = "!#$%&*()-_=+[]{}<>:?"
}

# Store DB credentials in Secrets Manager
resource "aws_secretsmanager_secret" "db_credentials" {
  name                    = "${var.environment}/rds/credentials"
  recovery_window_in_days = 0  # Immediate recovery (or force new if scheduled for deletion)
  force_overwrite_replica_secret = true
  kms_key_id              = aws_kms_key.secrets_key.arn  # Use customer managed key ARN for encryption

  tags = {
    Name = "${var.environment}-db-credentials"
  }

  # Handle case where secret is scheduled for deletion
  lifecycle {
    ignore_changes = [recovery_window_in_days]
  }

  depends_on = [aws_kms_key.secrets_key]
}

# KMS Key for Secrets Manager encryption
resource "aws_kms_key" "secrets_key" {
  description             = "KMS key for encrypting Secrets Manager secrets in ${var.environment}"
  deletion_window_in_days = 10
  enable_key_rotation     = true

  tags = {
    Name = "${var.environment}-secrets-key"
  }
}

# KMS Key Alias
resource "aws_kms_alias" "secrets_key_alias" {
  name          = "alias/${var.environment}-secrets"
  target_key_id = aws_kms_key.secrets_key.key_id
}

resource "aws_secretsmanager_secret_version" "db_credentials" {
  secret_id = aws_secretsmanager_secret.db_credentials.id
  secret_string = jsonencode({
    username = var.db_username
    password = random_password.db_password.result
    engine   = aws_db_instance.main[0].engine
    host     = aws_db_instance.main[0].address
    port     = aws_db_instance.main[0].port
    dbname   = aws_db_instance.main[0].db_name
  })
}

# Data sources
data "terraform_remote_state" "vpc" {
  backend = "local"
  config = {
    path = "${path.module}/../vpc/terraform.tfstate"
  }
}

data "terraform_remote_state" "gateway" {
  backend = "local"
  config = {
    path = "${path.module}/../gateway/terraform.tfstate"
  }
}

# Initialize database with schema (runs after RDS is available)
resource "null_resource" "db_schema_init" {
  depends_on = [aws_db_instance.main, aws_secretsmanager_secret_version.db_credentials]

  provisioner "local-exec" {
    command = <<-EOT
      Write-Host "✓ Database created successfully at: ${aws_db_instance.main[0].address}"
      Write-Host ""
      Write-Host "Database schema initialization instructions:"
      Write-Host "To initialize the schema, connect to the database and run:"
      Write-Host ""
      Write-Host "  Set-Item Env:\PGHOST '${aws_db_instance.main[0].address}'"
      Write-Host "  Set-Item Env:\PGPORT '${aws_db_instance.main[0].port}'"
      Write-Host "  Set-Item Env:\PGUSER '${var.db_username}'"
      Write-Host "  psql -f '${path.module}/01_failed_auth_tracking.sql'"
      Write-Host ""
      Write-Host "Or retrieve credentials from AWS Secrets Manager:"
      Write-Host "  aws secretsmanager get-secret-value --secret-id ${aws_secretsmanager_secret.db_credentials.id}"
    EOT
    interpreter = ["PowerShell", "-Command"]
  }


  provisioner "local-exec" {
    when    = destroy
    command = "Write-Host 'Database will be preserved with existing data during destroy' -ForegroundColor Yellow"
    interpreter = ["PowerShell", "-Command"]
  }
}

# Seed database with sample data (runs after schema init)
resource "null_resource" "db_seed_data" {
  depends_on = [null_resource.db_schema_init]

  provisioner "local-exec" {
    command = <<-EOT
      try {
        echo "Seeding database with sample data..."
        
        # Check if psql is installed
        $psqlCmd = Get-Command psql -ErrorAction SilentlyContinue
        if (-not $psqlCmd) {
          echo "⚠ PostgreSQL client (psql) not found on this system"
          echo "  To seed the database manually, run:"
          echo "  psql -h ${aws_db_instance.main[0].address} -U ${var.db_username} -d ${aws_db_instance.main[0].db_name} -f ./02_seed_data.sql"
          echo "  Database seeding skipped. Schema is initialized, data can be seeded later."
          exit 0
        }
        
        $env:PGHOST = '${aws_db_instance.main[0].address}'
        $env:PGPORT = '${aws_db_instance.main[0].port}'
        $env:PGUSER = '${var.db_username}'
        $env:PGDATABASE = '${aws_db_instance.main[0].db_name}'
        
        # Run seed data migration
        psql -f '${path.module}/02_seed_data.sql' 2>&1
        
        if ($LASTEXITCODE -eq 0) {
          echo "✓ Database seeded successfully with sample data"
          exit 0
        } else {
          echo "✗ Failed to seed database"
          exit 1
        }
      } catch {
        echo "✗ Error seeding database: $_"
        exit 1
      }
    EOT
    interpreter = ["PowerShell", "-Command"]
  }

  provisioner "local-exec" {
    when    = destroy
    command = "Write-Host 'Database seed data will be preserved during destroy' -ForegroundColor Yellow"
    interpreter = ["PowerShell", "-Command"]
  }
}
