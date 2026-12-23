# Outputs informativos para verificación posterior al apply (fases autorizadas).
# No exponen secretos.

output "t2_1a_nodegroup_name" {
  description = "Nombre del node group T2 en us-east-1a."
  value       = aws_eks_node_group.t2_1a.node_group_name
}

output "t2_1b_nodegroup_name" {
  description = "Nombre del node group T2 en us-east-1b."
  value       = aws_eks_node_group.t2_1b.node_group_name
}

output "t2_1c_nodegroup_name" {
  description = "Nombre del node group T2-1c en us-east-1b."
  value       = aws_eks_node_group.t2_1c.node_group_name
}

output "t2_1a_status" {
  description = "Estado del node group T2 1a."
  value       = aws_eks_node_group.t2_1a.status
}

output "t2_1b_status" {
  description = "Estado del node group T2 1b."
  value       = aws_eks_node_group.t2_1b.status
}

output "t2_1c_status" {
  description = "Estado del node group T2 1c."
  value       = aws_eks_node_group.t2_1c.status
}

output "shared_node_role_arn" {
  description = "ARN del IAM role de nodos reutilizado (NO eliminar al retirar el T3)."
  value       = data.aws_iam_role.nodes.arn
}

output "canary_scheduling_hint" {
  description = "Recordatorio del selector/toleration que deben usar las cargas canary."
  value = {
    toleration_key    = "omegaup.com/canary"
    toleration_value  = "true"
    toleration_effect = "NoSchedule"
    nodeselector_1a   = "omegaup.com/canary=t2-1a"
    nodeselector_1b   = "omegaup.com/canary=t2-1b"
  }
}
