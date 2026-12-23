# Module variables. All default values were CONFIRMED live through read-only
# operations (aws eks/ec2/iam describe-*) before this module was written. See
# the "Confirmed evidence" section in README.

variable "cluster_name" {
  description = "Name of the existing EKS cluster (read through a data source, not managed)."
  type        = string
  default     = "omegaup-eks-cluster"
}

variable "node_role_name" {
  description = <<-EOT
    Name of the EXISTING node IAM role, reused by the T2 groups.
    Confirmed: it is shared by the current T3 node group and the historical
    '-reserved' group. IMPORTANT: DO NOT delete this role (or its policies)
    when retiring T3; the T2 groups depend on it. See the "IAM role
    dependencies" section in README.
  EOT
  type        = string
  default     = "eksctl-omegaup-eks-cluster-nodegr-NodeInstanceRole-1DVAFFLTRG4JW"
}

variable "subnet_id_1a" {
  description = "Exact ID of the private subnet in us-east-1a (pins the AZ of node group t2-1a)."
  type        = string
  default     = "subnet-0201c193734a01645" # omegaup-eks-cluster-subnet-private-a, 192.168.32.0/20
}

variable "subnet_id_1b" {
  description = "Exact ID of the private subnet in us-east-1b (pins the AZ of node group t2-1b)."
  type        = string
  default     = "subnet-04b2d4d5664c55ecd" # omegaup-eks-cluster-subnet-private-b, 192.168.48.0/20
}

variable "instance_type" {
  description = "Target T2 instance type for the migration."
  type        = string
  default     = "t2.medium"
}

variable "ami_type" {
  description = "AMI type equivalent to the confirmed T3 configuration."
  type        = string
  default     = "AL2023_x86_64_STANDARD"
}

variable "capacity_type" {
  description = "Capacity type equivalent to the confirmed T3 configuration."
  type        = string
  default     = "ON_DEMAND"
}

variable "disk_size" {
  description = "Disk size per node (GiB). Confirmed as 35 on T3."
  type        = number
  default     = 35
}

# INDEPENDENT scaling per node group / AZ.
#
# Initial canary values: 1/1/1 in both groups (one node per AZ).
# Scale to final migration capacity by changing these variables (Terraform
# manages desired_size), using a targeted plan reviewed per group. The objective
# is documented in docs/eks-t2-migration-plan.md §4.3:
#   t2-1a → 3 / 3 / 5   ·   t2-1b → 2 / 2 / 4
# Scaling is independent by AZ to respect zonal PVCs (a pod with EBS in 1a
# needs T2 capacity in 1a, and vice versa).

# --- us-east-1a ---
variable "t2_1a_min_size" {
  description = "minSize of the T2 node group in us-east-1a. Canary: 1."
  type        = number
  default     = 1
}

variable "t2_1a_desired_size" {
  description = "desiredSize of the T2 node group in us-east-1a. Canary: 1. Final migration: 3."
  type        = number
  default     = 1
}

variable "t2_1a_max_size" {
  description = "maxSize of the T2 node group in us-east-1a. Canary: 1. Final migration: 5."
  type        = number
  default     = 1
}

# --- us-east-1b ---
variable "t2_1b_min_size" {
  description = "minSize of the T2 node group in us-east-1b. Canary: 1."
  type        = number
  default     = 1
}

variable "t2_1b_desired_size" {
  description = "desiredSize of the T2 node group in us-east-1b. Canary: 1. Final migration: 2."
  type        = number
  default     = 1
}

variable "t2_1b_max_size" {
  description = "maxSize of the T2 node group in us-east-1b. Canary: 1. Final migration: 4."
  type        = number
  default     = 1
}

# Kubernetes version and EKS AMI release of each T2 node group, INDEPENDENT per
# zone (one zone per plan and per apply).
# The defaults must always match what is deployed in EKS, so that a plan without
# -var-file shows no changes. A change of version for a zone is prepared in
# targets/<zone>-<version>.tfvars and is applied ONLY by passing that file with
# -var-file.
# After a successful apply of a zone, update that zone's defaults here and
# confirm that a plan without -var-file reports no changes; otherwise a later
# plan would try to move the node group back to the old version.
variable "t2_1a_version" {
  description = "Kubernetes version of the T2 node group in us-east-1a. Keep it equal to the version running in EKS; update it after each successful apply."
  type        = string
  default     = "1.35"

  validation {
    condition     = contains(["1.34", "1.35"], var.t2_1a_version)
    error_message = "t2_1a_version must be 1.34 (current) or 1.35 (target)."
  }
}

variable "t2_1a_release_version" {
  description = "EKS AMI release of the T2 node group in us-east-1a. Must belong to t2_1a_version and match the release running in EKS; update it after each successful apply."
  type        = string
  default     = "1.35.9-20261119"

  validation {
    condition     = startswith(var.t2_1a_release_version, "${var.t2_1a_version}.")
    error_message = "t2_1a_release_version must start with t2_1a_version (for example 1.35.9-20261119 for 1.35)."
  }
}

variable "t2_1b_version" {
  description = "Kubernetes version of the T2 node group in us-east-1b. Keep it equal to the version running in EKS; update it after each successful apply."
  type        = string
  default     = "1.35"

  validation {
    condition     = contains(["1.34", "1.35"], var.t2_1b_version)
    error_message = "t2_1b_version must be 1.34 (current) or 1.35 (target)."
  }
}

variable "t2_1b_release_version" {
  description = "EKS AMI release of the T2 node group in us-east-1b. Must belong to t2_1b_version and match the release running in EKS; update it after each successful apply."
  type        = string
  default     = "1.35.9-20261119"

  validation {
    condition     = startswith(var.t2_1b_release_version, "${var.t2_1b_version}.")
    error_message = "t2_1b_release_version must start with t2_1b_version (for example 1.35.9-20261119 for 1.35)."
  }
}

variable "common_labels" {
  description = <<-EOT
    Neutral label shared with T3 to allow scheduling on either node group during
    the transition. 'reserved=true' is NOT replicated (design decision: the
    investigation found no active consumers).
  EOT
  type        = map(string)
  default = {
    "omegaup.com/pool" = "workers"
    "role"             = "workers"
  }
}

variable "tags" {
  description = "AWS tags applied to the T2 node groups."
  type        = map(string)
  default = {
    "k8s"                 = "k8s"
    "omegaup.com/managed" = "terraform-eks-nodegroups"
    "omegaup.com/purpose" = "t3-to-t2-migration"
  }
}
