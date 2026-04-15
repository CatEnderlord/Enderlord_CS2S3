# Lambda Layer for Python dependencies (psycopg2, etc.)
# This creates an archive with the Lambda layer structure
data "archive_file" "psycopg2_layer_zip" {
  type        = "zip"
  source_dir  = "${path.module}/layer"
  output_path = "${path.module}/lambda_layer_psycopg2.zip"
}

resource "aws_lambda_layer_version" "psycopg2" {
  filename   = data.archive_file.psycopg2_layer_zip.output_path
  layer_name = "${var.environment}-psycopg2-layer"

  source_code_hash = data.archive_file.psycopg2_layer_zip.output_base64sha256

  compatible_runtimes = ["python3.11", "python3.12"]

  depends_on = [data.archive_file.psycopg2_layer_zip]
}
