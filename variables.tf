variable "aws-infra-region" {
  type        = string
  description = "place where all resources will be stored for this config"
}

variable "standard_ec2vpn_tag_bundle" {
  type = object({
    Proj        = string
    Environment = string
    Tier        = string
    Workload    = string
  })
  default = {
    Proj        = "ec2vpn"
    Environment = "non-prod"
    Tier        = "C"
    Workload    = "not selected"
  }
  description = "list of tags which would be fitted to almost every resource to allow for finding this infra"
}

variable "vpc_id" {
  type        = string
  description = "vpc id to where the vpn infra will be deployed"
}

variable "vpc_cidr" {
  description = "whatever the data type for cird block is"
}

variable "igw_id" {
  type        = string
  description = "id of the internet gateway for the vpn subnet to bound to"
}