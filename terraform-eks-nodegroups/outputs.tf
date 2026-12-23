# Informational outputs for post-apply verification (authorized phases).
# They do not expose secrets.

output "t2_1a_nodegroup_name" {
  description = "Name of the T2 node group in us-east-1a."
  value       = aws_eks_node_group.t2_1a.node_group_name
}

output "t2_1b_nodegroup_name" {
  description = "Name of the T2 node group in us-east-1b."
  value       = aws_eks_node_group.t2_1b.node_group_name
}

output "t2_1c_nodegroup_name" {
  description = "Name of the T2-1c node group in us-east-1b."
  value       = aws_eks_node_group.t2_1c.node_group_name
}

output "t2_1a_status" {
  description = "Status of the T2 1a node group."
  value       = aws_eks_node_group.t2_1a.status
}

output "t2_1b_status" {
  description = "Status of the T2 1b node group."
  value       = aws_eks_node_group.t2_1b.status
}

output "t2_1c_status" {
  description = "Status of the T2 1c node group."
  value       = aws_eks_node_group.t2_1c.status
}

output "shared_node_role_arn" {
  description = "ARN of the reused node IAM role (DO NOT delete when retiring T3)."
  value       = data.aws_iam_role.nodes.arn
}

output "canary_scheduling_hint" {
  description = "Reminder of the selector/toleration that canary workloads must use."
  value = {
    toleration_key    = "omegaup.com/canary"
    toleration_value  = "true"
    toleration_effect = "NoSchedule"
    nodeselector_1a   = "omegaup.com/canary=t2-1a"
    nodeselector_1b   = "omegaup.com/canary=t2-1b"
  }
}
