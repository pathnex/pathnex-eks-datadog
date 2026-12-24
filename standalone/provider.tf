provider "aws" {
  region = var.aws_region
}

output "cluster_name" {
  value = aws_eks_cluster.pathnex.name
}

output "region" {
  value = var.aws_region
}
