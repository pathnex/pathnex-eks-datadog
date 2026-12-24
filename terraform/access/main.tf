variable "viewer_arn" {
  description = "Optional IAM role or user for read-only lab access"
  type        = string
  default     = ""
}
resource "aws_eks_access_entry" "viewer" {
  count         = var.viewer_arn == "" ? 0 : 1
  cluster_name  = var.cluster_name
  principal_arn = var.viewer_arn
  type          = "STANDARD"
}
resource "aws_eks_access_policy_association" "viewer" {
  count         = length(aws_eks_access_entry.viewer)
  cluster_name  = var.cluster_name
  principal_arn = aws_eks_access_entry.viewer[count.index].principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSViewPolicy"
  access_scope {
    type = "cluster"
  }
}

variable "deployment_role_arn" {
  description = "IAM role assumed by GitHub Actions for this EKS lab."
  type        = string
  validation {
    condition     = can(regex("^arn:aws:iam::[0-9]{12}:role/.+$", var.deployment_role_arn)) && var.deployment_role_arn != var.viewer_arn
    error_message = "Use the IAM role ARN from AWS_ROLE_ARN and keep LAB_VIEWER_ARN separate."
  }
}

resource "aws_eks_access_entry" "deployment" {
  cluster_name  = var.cluster_name
  principal_arn = var.deployment_role_arn
  type          = "STANDARD"
}

# The Datadog chart installs cluster-wide RBAC and custom resource definitions.
resource "aws_eks_access_policy_association" "deployment" {
  cluster_name  = aws_eks_access_entry.deployment.cluster_name
  principal_arn = aws_eks_access_entry.deployment.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}
