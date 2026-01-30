variable "ami_id" {
  description = "AMI ID to use for the instance"
  type        = string
}

variable "instance_type" {
  description = "EC2 instance type"
  default     = "t3.micro"
}

variable "subnet_id" {
  description = "The Subnet ID to deploy into"
  type        = string
}

variable "security_group_ids" {
  description = "List of Security Group IDs to associate"
  type        = list(string)
}

variable "name" {
  description = "Name tag for the instance"
  type        = string
}

variable "iam_instance_profile" {
  description = "IAM instance profile name"
  type        = string
  default     = null
}

variable "project_name" {
  description = "Project name tag prefix (optional/legacy, better used in name construction)"
  type        = string
}
