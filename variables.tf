# variables.tf

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = " project name"
  type        = string
  default     = "lab-image-proc"
}

# Usaremos un "random_id" para asegurar que el nombre del bucket de S3 sea único mundialmente

resource "random_id" "bucket_suffix" {
  byte_length = 4
}

# --- Recurso: Base de Datos DynamoDB ---

resource "aws_dynamodb_table" "metadata_table" {
  name         = "${var.project_name}-metadata"
  billing_mode = "PAY_PER_REQUEST"
  hash_key     = "image_name"
  range_key    = "processed_at"

  attribute {
    name = "image_name"
    type = "S"
  }

  attribute {
    name = "processed_at"
    type = "S"
  }

  tags = {
    Project     = var.project_name
    Environment = "Lab"
  }
}

# --- Recurso: Bucket de S3 (Almacenamiento) ---

resource "aws_s3_bucket" "source_bucket" {
  bucket = "${var.project_name}-upload-${random_id.bucket_suffix.hex}"

  force_destroy = true

  tags = {
    Project     = var.project_name
    Environment = "Lab"
  }
}

# main.tf - Continuación

# --- Seguridad: Rol de IAM para la Lambda ---

# 1. Creamos el "Uniforme" (El Rol)
# Definimos quién puede ponerse este uniforme (Solo el servicio Lambda)
data "aws_iam_policy_document" "lambda_assume_role" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "lambda_processor_role" {
  name               = "${var.project_name}-lambda-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume_role.json
}

# 2. Definimos las "Reglas" (La Política de permisos básicos y S3/DynamoDB)
data "aws_iam_policy_document" "lambda_permissions" {
  # Permiso para Logs (Básico para cualquier Lambda)
  statement {
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["arn:aws:logs:*:*:*"]
  }
  # Permiso para Leer del Bucket S3 que creamos
  statement {
    actions = [
      "s3:GetObject",
      "s3:HeadObject" # Necesario para leer metadatos
    ]
    # Hacemos referencia al ARN del bucket que definimos arriba
    resources = ["${aws_s3_bucket.source_bucket.arn}/*"]
  }
  # Permiso para Escribir en la Tabla DynamoDB que creamos
  statement {
    actions = [
      "dynamodb:PutItem"
    ]
    # Hacemos referencia al ARN de la tabla
    resources = [aws_dynamodb_table.metadata_table.arn]
  }
}

# 3. "Pegamos" las reglas al uniforme (Adjuntar Política al Rol)
resource "aws_iam_role_policy" "lambda_policy_attachment" {
  name   = "${var.project_name}-lambda-policy"
  role   = aws_iam_role.lambda_processor_role.id
  policy = data.aws_iam_policy_document.lambda_permissions.json
}

# main.tf - Continuación

# --- Recurso: Función Lambda ---

# 1. Comprimir el código Python automáticamente
data "archive_file" "lambda_zip" {
  type        = "zip"
  source_dir  = "${path.module}/lambda/"                     # Dónde está el código
  output_path = "${path.module}/lambda_function_payload.zip" # Dónde guardar el zip temporal
}

# 2. Crear la función Lambda
resource "aws_lambda_function" "processor_function" {
  filename      = data.archive_file.lambda_zip.output_path
  function_name = "${var.project_name}-function"
  role          = aws_iam_role.lambda_processor_role.arn # Le asignamos el "uniforme" (Rol) creado antes
  handler       = "index.handler"                        # NombreDelArchivo.NombreDeLaFuncion
  runtime       = "python3.9"

  # Detectar cambios en el código para volver a desplegar si es necesario
  source_code_hash = data.archive_file.lambda_zip.output_base64sha256

  # Pasar el nombre de la tabla como variable de entorno al código Python
  environment {
    variables = {
      TABLE_NAME = aws_dynamodb_table.metadata_table.name
    }
  }
}

# main.tf - Final

# --- El Detonador: Integración S3 y Lambda ---

# 1. Dar permiso a S3 para que pueda llamar a nuestra Lambda
resource "aws_lambda_permission" "allow_s3_to_call_lambda" {
  statement_id  = "AllowS3Invoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.processor_function.function_name
  principal     = "s3.amazonaws.com"
  source_arn    = aws_s3_bucket.source_bucket.arn # Solo ESTE bucket puede llamarla
}

# 2. Configurar el bucket para que envíe notificaciones a la Lambda
resource "aws_s3_bucket_notification" "bucket_notification" {
  bucket = aws_s3_bucket.source_bucket.id

  lambda_function {
    lambda_function_arn = aws_lambda_function.processor_function.arn
    events              = ["s3:ObjectCreated:*"] # Se activa al crear/subir cualquier archivo
  }

  # Esta configuración depende de que el permiso anterior exista
  depends_on = [aws_lambda_permission.allow_s3_to_call_lambda]
}
