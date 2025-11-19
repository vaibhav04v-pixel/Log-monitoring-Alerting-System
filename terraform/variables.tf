variable "aws_region" {
  description = "AWS region where all resources will be created"
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Prefix for tagging and naming AWS resources"
  type        = string
  default     = "cloudwatch-log-monitor"
}

variable "alert_email" {
  description = "Email address that will receive SNS alerts"
  type        = string
}

