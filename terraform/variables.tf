variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Project name used for tagging and naming resources"
  type        = string
  default     = "ec2-web-server"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

# ==============================================================
# VPC INPUTS
# Get these from: terraform output in your aws-vpc-from-scratch lab
# Run: terraform output vpc_id   /   terraform output public_subnet_ids
# ==============================================================
variable "vpc_id" {
  description = "ID of the VPC to deploy into (from aws-vpc-from-scratch)"
  type        = string
}

variable "public_subnet_ids" {
  description = "List of public subnet IDs for the ALB (from aws-vpc-from-scratch)"
  type        = list(string)
}

variable "private_app_subnet_ids" {
  description = "List of private app subnet IDs for EC2 instances (from aws-vpc-from-scratch)"
  type        = list(string)
}

# ==============================================================
# EC2 SETTINGS
# ==============================================================
variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t2.micro"  # Free tier eligible
}

variable "ami_id" {
  description = "Amazon Machine Image ID — Amazon Linux 2023 in us-east-1"
  type        = string
  default     = "ami-0c02fb55956c7d316"  # Amazon Linux 2023, us-east-1
}

# ==============================================================
# AUTO SCALING
# ==============================================================
variable "asg_min_size" {
  description = "Minimum number of EC2 instances in the ASG"
  type        = number
  default     = 2  # 2 minimum = always have instances in 2 AZs for HA
}

variable "asg_max_size" {
  description = "Maximum number of EC2 instances in the ASG"
  type        = number
  default     = 4
}

variable "asg_desired_capacity" {
  description = "Desired number of EC2 instances at launch"
  type        = number
  default     = 2
}
