resource "aws_launch_template" "worker" {
  tags        = { Lab = var.cluster_name }
  name_prefix = "${var.cluster_name}-worker-"

  block_device_mappings {
    device_name = "/dev/xvda"
    ebs {
      volume_type           = "gp3"
      volume_size           = 20
      delete_on_termination = true
      encrypted             = true
    }
  }
}

resource "aws_eks_node_group" "pathnex-NG" {
  cluster_name    = var.cluster_name
  node_group_name = "pathnex-datadog-ng"

  node_role_arn = data.aws_iam_role.lab.arn

  subnet_ids = local.subnet_ids

  version        = "1.35"
  ami_type       = "AL2023_x86_64_STANDARD"
  capacity_type  = "SPOT"
  instance_types = ["c7i-flex.large"]

  launch_template {
    id      = aws_launch_template.worker.id
    version = tostring(aws_launch_template.worker.latest_version)
  }

  scaling_config {
    desired_size = 1
    min_size     = 1
    max_size     = 1
  }

  update_config {
    max_unavailable = 1
    update_strategy = "DEFAULT"
  }

}

data "aws_iam_role" "lab" {
  name = "${var.cluster_name}-node-role"
}
