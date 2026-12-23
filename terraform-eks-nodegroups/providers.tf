# Módulo Terraform AISLADO para la migración EKS T3 → T2.
#
# Este módulo gestiona EXCLUSIVAMENTE los managed node groups T2 declarados
# aquí. Todo lo demás (cluster, VPC, subnets, IAM role, SGs) se CONSULTA por
# data sources: este estado NO gestiona ni modifica esos recursos existentes.
#
# NO forma parte del directorio terraform/ existente. Tiene su propio estado,
# su propio backend y su propia versión de provider.

terraform {
  # Terraform local es v1.16.5. Fijamos un mínimo que soporta S3 native locking
  # (use_lockfile, requiere >= 1.10) sin exigir una versión mayor de la instalada.
  required_version = ">= 1.10, < 2.0"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # Versión CONCRETA fijada (no rango de familia) por decisión de diseño:
      # evita actualizaciones automáticas dentro de 6.x. 6.68.0 es la versión
      # fijada intencionalmente tras validar el diseño; existen versiones 6.x
      # posteriores (p. ej. 6.74.0 al 2026-10-12) y el pin solo se sube por
      # decisión explícita. Compatible con TF 1.16.x.
      version = "6.68.0"
    }
  }

  # Backend S3 dedicado y aislado. El bucket se crea por fuera (ver README,
  # sección "Bootstrap del backend") ANTES de 'terraform init'. S3 native
  # locking (use_lockfile) — sin DynamoDB. Cifrado SSE-S3 (AES256).
  backend "s3" {
    bucket       = "omegaup-tfstate-eks-nodegroups"
    key          = "eks-nodegroups/t2/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = "us-east-1"
}
