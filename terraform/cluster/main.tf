resource "aws_eks_cluster" "pathnex" {
  name     = var.cluster_name
  role_arn = data.aws_iam_role.lab.arn
  version  = "1.35"

  access_config {
    authentication_mode = "API_AND_CONFIG_MAP"
  }
  upgrade_policy {
    support_type = "STANDARD"
  }

  vpc_config {
    subnet_ids = local.subnet_ids

    endpoint_public_access  = true
    endpoint_private_access = true

    public_access_cidrs = [
      "0.0.0.0/0"
    ]
  }
  zonal_shift_config {
    enabled = false
  }

}

data "aws_iam_role" "lab" {
  name = "${var.cluster_name}-cluster-role"
}
