# Los ÚNICOS recursos gestionados por el estado de este módulo: managed node
# groups T2 fijados a una sola subnet por recurso para garantizar su zona
# (EKS no reparte un grupo multi-subnet de forma determinista por AZ).
#
# T2-1a y T2-1b conservan su configuración canary histórica sin cambios: taint
# NoSchedule + etiqueta exclusiva por grupo, de modo que solo las cargas canary
# con toleration y nodeSelector aterricen en ellos.

resource "aws_eks_node_group" "t2_1a" {
  cluster_name    = data.aws_eks_cluster.this.name
  node_group_name = "omegaup-eks-nodes-t2-1a"
  node_role_arn   = data.aws_iam_role.nodes.arn

  subnet_ids     = [data.aws_subnet.private_1a.id] # fija us-east-1a
  instance_types = [var.instance_type]
  ami_type       = var.ami_type
  capacity_type  = var.capacity_type
  disk_size      = var.disk_size

  # Per-zone version (independent variables; see variables.tf).
  version         = var.t2_1a_version
  release_version = var.t2_1a_release_version

  scaling_config {
    min_size     = var.t2_1a_min_size
    desired_size = var.t2_1a_desired_size
    max_size     = var.t2_1a_max_size
  }

  update_config {
    max_unavailable = 1
  }

  # Etiqueta neutral compartida (sin 'reserved') + etiqueta EXCLUSIVA del grupo.
  labels = merge(var.common_labels, {
    "omegaup.com/canary" = "t2-1a"
  })

  # Taint de canary: evita que cargas sin toleration caigan aquí.
  taint {
    key    = "omegaup.com/canary"
    value  = "true"
    effect = "NO_SCHEDULE"
  }

  tags = merge(var.tags, { "Name" = "omegaup-eks-nodes-t2-1a" })
}

resource "aws_eks_node_group" "t2_1b" {
  cluster_name    = data.aws_eks_cluster.this.name
  node_group_name = "omegaup-eks-nodes-t2-1b"
  node_role_arn   = data.aws_iam_role.nodes.arn

  subnet_ids     = [data.aws_subnet.private_1b.id] # fija us-east-1b
  instance_types = [var.instance_type]
  ami_type       = var.ami_type
  capacity_type  = var.capacity_type
  disk_size      = var.disk_size

  # Per-zone version (independent variables; see variables.tf).
  version         = var.t2_1b_version
  release_version = var.t2_1b_release_version

  scaling_config {
    min_size     = var.t2_1b_min_size
    desired_size = var.t2_1b_desired_size
    max_size     = var.t2_1b_max_size
  }

  update_config {
    max_unavailable = 1
  }

  labels = merge(var.common_labels, {
    "omegaup.com/canary" = "t2-1b"
  })

  taint {
    key    = "omegaup.com/canary"
    value  = "true"
    effect = "NO_SCHEDULE"
  }

  tags = merge(var.tags, { "Name" = "omegaup-eks-nodes-t2-1b" })
}

# Proposed third general-worker node group. It starts with neutral worker labels,
# no canary marker, and a temporary activation taint. Deploy the node-exporter
# toleration first; see README.md for the reviewed two-stage activation flow.
resource "aws_eks_node_group" "t2_1c" {
  cluster_name    = data.aws_eks_cluster.this.name
  node_group_name = "omegaup-eks-nodes-t2-1c"
  node_role_arn   = data.aws_iam_role.nodes.arn

  subnet_ids     = [data.aws_subnet.private_1b.id] # fija us-east-1b
  instance_types = ["t2.medium"]
  ami_type       = "AL2023_x86_64_STANDARD"
  capacity_type  = "ON_DEMAND"
  disk_size      = 50

  version         = "1.35"
  release_version = "1.35.9-20261119"

  scaling_config {
    min_size     = 1
    desired_size = 1
    max_size     = 1
  }

  update_config {
    max_unavailable = 1
  }

  labels = {
    "omegaup.com/pool" = "workers"
    "role"             = "workers"
  }

  taint {
    key    = "omegaup.com/activation"
    value  = "pending"
    effect = "NO_SCHEDULE"
  }

  tags = merge(var.tags, { "Name" = "omegaup-eks-nodes-t2-1c" })
}
