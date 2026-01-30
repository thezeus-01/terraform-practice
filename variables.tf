variable "region" {
  description = "AWS Region"
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project Name"
  default     = "my-tf-project"
}

variable "vpc_cidr" {
  description = "VPC CIDR"
  default     = "42.0.0.0/16"
}
