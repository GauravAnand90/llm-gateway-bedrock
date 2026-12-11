terraform {
  required_version = ">= 1.5"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.70"
    }
  }
}

provider "aws" {
  region = var.region
}

data "aws_caller_identity" "current" {}

# Least-privilege IAM user for the gateway (Bedrock invoke only).
# Access key is created manually so the secret never lands in terraform state.
resource "aws_iam_user" "gateway" {
  name = "${var.project}-svc"
  tags = local.tags
}

data "aws_iam_policy_document" "bedrock_invoke" {
  statement {
    sid = "InvokeModels"
    actions = [
      "bedrock:InvokeModel",
      "bedrock:InvokeModelWithResponseStream",
    ]
    resources = [
      "arn:aws:bedrock:*::foundation-model/*",
      "arn:aws:bedrock:*:${data.aws_caller_identity.current.account_id}:inference-profile/*",
    ]
  }
}

resource "aws_iam_policy" "bedrock_invoke" {
  name   = "${var.project}-bedrock-invoke"
  policy = data.aws_iam_policy_document.bedrock_invoke.json
}

resource "aws_iam_user_policy_attachment" "gateway" {
  user       = aws_iam_user.gateway.name
  policy_arn = aws_iam_policy.bedrock_invoke.arn
}

# Cost safety net - email alert at 80% of monthly limit
resource "aws_budgets_budget" "monthly" {
  name         = "${var.project}-monthly"
  budget_type  = "COST"
  limit_amount = var.monthly_budget_usd
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = [var.alert_email]
  }
}

locals {
  tags = {
    Project   = var.project
    ManagedBy = "terraform"
  }
}
