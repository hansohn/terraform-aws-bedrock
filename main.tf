################################################################################
# Main
################################################################################

data "aws_partition" "current" {}

locals {
  partition = data.aws_partition.current.partition

  tags = merge(var.tags, { Name = var.name })
}
