variable "cluster_name" {
  type = string
}

variable "node_group_name" {
  type    = string
  default = "general"
}

variable "subnet_ids" {
  type = list(string)
}

variable "instance_types" {
  type    = list(string)
  default = ["m6i.large"]
}

variable "ami_type" {
  type    = string
  default = "AL2_x86_64"
}

variable "capacity_type" {
  type    = string
  default = "ON_DEMAND"
}

variable "min_size" {
  type    = number
  default = 2
}

variable "max_size" {
  type    = number
  default = 10
}

variable "desired_size" {
  type    = number
  default = 3
}

variable "root_volume_size_gb" {
  type    = number
  default = 50
}

variable "kms_key_arn" {
  description = "KMS key ARN for EBS encryption"
  type        = string
  default     = null
}

variable "node_labels" {
  type    = map(string)
  default = {}
}

variable "node_taints" {
  description = "List of taints to apply to the node group"
  type = list(object({
    key    = string
    value  = string
    effect = string
  }))
  default = []
}

variable "tags" {
  type    = map(string)
  default = {}
}
