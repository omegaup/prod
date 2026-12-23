# ISOLATED Terraform module for the EKS T3 → T2 migration.
#
# This module manages EXCLUSIVELY the T2 managed node groups declared
# here. Everything else (cluster, VPC, subnets, IAM role, SGs) is READ through
# data sources: this state does NOT manage or modify those existing resources.
#
# It is NOT part of the existing terraform/ directory. It has its own state,
# backend, and provider version.

terraform {
  # Local Terraform is v1.16.5. Set a minimum that supports S3 native locking
  # (use_lockfile requires >= 1.10) without requiring a newer installed version.
  required_version = ">= 1.10, < 2.0"

  required_providers {
    aws = {
      source = "hashicorp/aws"
      # CONCRETE pinned version (not a family range) by design:
      # avoids automatic updates within 6.x. 6.68.0 is intentionally pinned
      # after validating the design; later 6.x versions exist (e.g. 6.74.0 on
      # 2026-10-12), and the pin is raised only by explicit decision.
      # Compatible with TF 1.16.x.
      version = "6.68.0"
    }
  }

  # Dedicated and isolated S3 backend. The bucket is created externally (see
  # the "Backend bootstrap" section in README) BEFORE 'terraform init'. S3
  # native locking (use_lockfile) — no DynamoDB. SSE-S3 encryption (AES256).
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
