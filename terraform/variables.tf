variable "aws_region" {
  description = "AWS region to deploy into"
  type        = string
  default     = "ap-south-1"
}

variable "project_name" {
  description = "Prefix used for resource names/tags"
  type        = string
  default     = "ecommerce"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.0.1.0/24"
}

variable "instance_type" {
  description = "EC2 size (t3.small = 2 GB RAM, enough for 5 services + MongoDB)"
  type        = string
  default     = "t3.small"
}

variable "key_name" {
  description = "Existing EC2 key pair name for SSH (optional)"
  type        = string
  default     = null
}

variable "ssh_cidr" {
  description = "CIDR allowed to SSH into the instance"
  type        = string
  default     = "0.0.0.0/0"
}

variable "dockerhub_user" {
  description = "Docker Hub namespace hosting the images"
  type        = string
  default     = "karan11619"
}

variable "image_tag" {
  type    = string
  default = "latest"
}

variable "jwt_secret" {
  description = "JWT secret for the user service"
  type        = string
  default     = "change_me_in_prod"
  sensitive   = true
}
