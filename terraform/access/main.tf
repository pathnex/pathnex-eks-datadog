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
