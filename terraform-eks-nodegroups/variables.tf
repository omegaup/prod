# Variables del módulo. Todos los valores por defecto fueron CONFIRMADOS en vivo
# mediante operaciones de solo lectura (aws eks/ec2/iam describe-*) antes de
# escribir este módulo. Ver README, sección "Evidencia confirmada".

variable "cluster_name" {
  description = "Nombre del cluster EKS existente (se consulta por data source, no se gestiona)."
  type        = string
  default     = "omegaup-eks-cluster"
}

variable "node_role_name" {
  description = <<-EOT
    Nombre del IAM role de nodos EXISTENTE, reutilizado por los T2.
    Confirmado: lo comparten el node group T3 actual y el histórico '-reserved'.
    IMPORTANTE: NO eliminar este role (ni sus políticas) al retirar el T3; los
    T2 dependen de él. Ver README, sección "Dependencias del IAM role".
  EOT
  type        = string
  default     = "eksctl-omegaup-eks-cluster-nodegr-NodeInstanceRole-1DVAFFLTRG4JW"
}

variable "subnet_id_1a" {
  description = "ID exacto de la subnet privada en us-east-1a (fija la AZ del node group t2-1a)."
  type        = string
  default     = "subnet-0201c193734a01645" # omegaup-eks-cluster-subnet-private-a, 192.168.32.0/20
}

variable "subnet_id_1b" {
  description = "ID exacto de la subnet privada en us-east-1b (fija la AZ del node group t2-1b)."
  type        = string
  default     = "subnet-04b2d4d5664c55ecd" # omegaup-eks-cluster-subnet-private-b, 192.168.48.0/20
}

variable "instance_type" {
  description = "Tipo de instancia T2 objetivo de la migración."
  type        = string
  default     = "t2.medium"
}

variable "ami_type" {
  description = "AMI type, equivalente al T3 confirmado."
  type        = string
  default     = "AL2023_x86_64_STANDARD"
}

variable "capacity_type" {
  description = "Tipo de capacidad, equivalente al T3 confirmado."
  type        = string
  default     = "ON_DEMAND"
}

variable "disk_size" {
  description = "Tamaño de disco por nodo (GiB). Confirmado 35 en el T3."
  type        = number
  default     = 35
}

# Escalado INDEPENDIENTE por node group / AZ.
#
# Valores iniciales del canary: 1/1/1 en ambos grupos (un nodo por AZ).
# El escalado a la capacidad de migración definitiva se hace cambiando estas
# variables (Terraform gestiona desired_size), con plan dirigido y revisado por
# grupo. Objetivo documentado en docs/eks-t2-migration-plan.md §4.3:
#   t2-1a → 3 / 3 / 5   ·   t2-1b → 2 / 2 / 4
# El escalado por AZ es independiente para respetar los PVC zonales (un pod con
# EBS en 1a necesita capacidad T2 en 1a, y viceversa).

# --- us-east-1a ---
variable "t2_1a_min_size" {
  description = "minSize del node group T2 en us-east-1a. Canary: 1."
  type        = number
  default     = 1
}

variable "t2_1a_desired_size" {
  description = "desiredSize del node group T2 en us-east-1a. Canary: 1. Migración definitiva: 3."
  type        = number
  default     = 1
}

variable "t2_1a_max_size" {
  description = "maxSize del node group T2 en us-east-1a. Canary: 1. Migración definitiva: 5."
  type        = number
  default     = 1
}

# --- us-east-1b ---
variable "t2_1b_min_size" {
  description = "minSize del node group T2 en us-east-1b. Canary: 1."
  type        = number
  default     = 1
}

variable "t2_1b_desired_size" {
  description = "desiredSize del node group T2 en us-east-1b. Canary: 1. Migración definitiva: 2."
  type        = number
  default     = 1
}

variable "t2_1b_max_size" {
  description = "maxSize del node group T2 en us-east-1b. Canary: 1. Migración definitiva: 4."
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
    Etiqueta neutral compartida con el T3 para permitir scheduling en cualquiera
    de los dos node groups durante la transición. NO se replica 'reserved=true'
    (decisión de diseño: la investigación no encontró consumidores activos).
  EOT
  type        = map(string)
  default = {
    "omegaup.com/pool" = "workers"
    "role"             = "workers"
  }
}

variable "tags" {
  description = "Tags AWS aplicados a los node groups T2."
  type        = map(string)
  default = {
    "k8s"                 = "k8s"
    "omegaup.com/managed" = "terraform-eks-nodegroups"
    "omegaup.com/purpose" = "t3-to-t2-migration"
  }
}
