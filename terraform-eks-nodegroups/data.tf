# Data sources: SOLO LECTURA de recursos preexistentes.
# Ninguno de estos bloques crea, modifica ni destruye nada. Si alguno no
# resuelve (por un cambio de nombre/ID), 'terraform plan' falla en lectura
# de forma inofensiva, antes de tocar nada.

# Cluster EKS existente (para cluster_name y, si se necesita, endpoint/CA).
data "aws_eks_cluster" "this" {
  name = var.cluster_name
}

# IAM role de nodos existente, reutilizado por los T2. Confirmado compartido
# por el node group T3 y el histórico '-reserved'. Se consume solo su ARN;
# EKS managed crea su propio instance profile apuntando a este role.
data "aws_iam_role" "nodes" {
  name = var.node_role_name
}

# Subnets privadas existentes, referenciadas por ID exacto (no por tag) para
# evitar deriva. Cada data source valida la AZ esperada mediante una
# `postcondition` dentro de `lifecycle` (disponible desde Terraform 1.2, por
# tanto compatible con 1.16.5). Se usa `postcondition` con `self` —no
# `precondition`— porque el atributo availability_zone solo se conoce DESPUÉS
# de leer el data source. Si la subnet resuelve a otra AZ, la operación falla
# con un mensaje claro ANTES de crear ningún node group.
data "aws_subnet" "private_1a" {
  id = var.subnet_id_1a

  lifecycle {
    postcondition {
      condition     = self.availability_zone == "us-east-1a"
      error_message = "subnet_id_1a (${var.subnet_id_1a}) debe estar en us-east-1a, pero está en ${self.availability_zone}."
    }
  }
}

data "aws_subnet" "private_1b" {
  id = var.subnet_id_1b

  lifecycle {
    postcondition {
      condition     = self.availability_zone == "us-east-1b"
      error_message = "subnet_id_1b (${var.subnet_id_1b}) debe estar en us-east-1b, pero está en ${self.availability_zone}."
    }
  }
}
