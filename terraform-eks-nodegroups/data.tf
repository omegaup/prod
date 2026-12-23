# Data sources: READ-ONLY access to pre-existing resources.
# None of these blocks creates, modifies, or destroys anything. If one fails
# to resolve (because of a name/ID change), 'terraform plan' fails while reading
# harmlessly, before touching anything.

# Existing EKS cluster (for cluster_name and, if needed, endpoint/CA).
data "aws_eks_cluster" "this" {
  name = var.cluster_name
}

# Existing node IAM role, reused by the T2 groups. Confirmed to be shared by
# the T3 node group and the historical '-reserved' group. Only its ARN is used;
# EKS managed creates its own instance profile pointing to this role.
data "aws_iam_role" "nodes" {
  name = var.node_role_name
}

# Existing private subnets, referenced by exact ID (not by tag) to avoid drift.
# Each data source validates the expected AZ through a `postcondition` inside
# `lifecycle` (available since Terraform 1.2 and therefore compatible with
# 1.16.5). `postcondition` with `self` is used—not `precondition`—because the
# availability_zone attribute is known only AFTER reading the data source. If
# a subnet resolves to another AZ, the operation fails with a clear message
# BEFORE creating any node group.
data "aws_subnet" "private_1a" {
  id = var.subnet_id_1a

  lifecycle {
    postcondition {
      condition     = self.availability_zone == "us-east-1a"
      error_message = "subnet_id_1a (${var.subnet_id_1a}) must be in us-east-1a, but is in ${self.availability_zone}."
    }
  }
}

data "aws_subnet" "private_1b" {
  id = var.subnet_id_1b

  lifecycle {
    postcondition {
      condition     = self.availability_zone == "us-east-1b"
      error_message = "subnet_id_1b (${var.subnet_id_1b}) must be in us-east-1b, but is in ${self.availability_zone}."
    }
  }
}
