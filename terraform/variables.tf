variable "region" {
  type    = string
  default = "us-east-1"
}

variable "project" {
  type    = string
  default = "llm-gateway"
}

variable "monthly_budget_usd" {
  type    = string
  default = "10"
}

variable "alert_email" {
  type        = string
  description = "Email for AWS budget alerts"
}
