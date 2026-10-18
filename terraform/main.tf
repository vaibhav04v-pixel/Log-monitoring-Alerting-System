terraform {
  required_version = ">= 1.6.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.61"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

locals {
  project_name          = var.project_name
  log_group_name        = "/app/logs"
  lambda_function_name  = "${var.project_name}-alarm-handler"
  sns_topic_name        = "error-alerts-topic"
  lambda_log_group_name = "/aws/lambda/${var.project_name}-alarm-handler"
}

# CloudWatch log group that receives application logs
resource "aws_cloudwatch_log_group" "app_logs" {
  name              = local.log_group_name
  retention_in_days = 14
  tags = {
    Project = local.project_name
  }
}

# Metric filter detects the literal word "ERROR" inside log events
resource "aws_cloudwatch_log_metric_filter" "error_filter" {
  name           = "${local.project_name}-error-filter"
  log_group_name = aws_cloudwatch_log_group.app_logs.name
  pattern        = "\"ERROR\""

  metric_transformation {
    name      = "ErrorCount"
    namespace = "${local.project_name}/logs"
    value     = "1"
  }
}

# data "archive_file" "lambda_package" {
#  type        = "zip"
#  source_dir  = "${path.module}/lambda"
#  output_path = "${path.module}/lambda/dist.zip"
# }



data "archive_file" "lambda_package" {
  type        = "zip"
  source_dir  = "${path.module}/lambda"
  output_path = "${path.module}/lambda-package.zip"

  excludes = ["dist.zip"]
}


data "aws_iam_policy_document" "lambda_assume" {
  statement {
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["lambda.amazonaws.com"]
    }
  }
}

# Inline policy grants the Lambda access to publish to SNS and write logs
data "aws_iam_policy_document" "lambda_permissions" {
  statement {
    sid    = "AllowSNSPublish"
    effect = "Allow"
    actions = [
      "sns:Publish"
    ]
    resources = [aws_sns_topic.error_alerts.arn]
  }

  statement {
    sid    = "AllowCloudWatchLogs"
    effect = "Allow"
    actions = [
      "logs:CreateLogGroup",
      "logs:CreateLogStream",
      "logs:PutLogEvents"
    ]
    resources = ["arn:aws:logs:*:*:*"]
  }
}

resource "aws_iam_role" "lambda_role" {
  name               = "${local.project_name}-lambda-role"
  assume_role_policy = data.aws_iam_policy_document.lambda_assume.json
  tags = {
    Project = local.project_name
  }
}

resource "aws_iam_role_policy" "lambda_policy" {
  name   = "${local.project_name}-lambda-policy"
  role   = aws_iam_role.lambda_role.id
  policy = data.aws_iam_policy_document.lambda_permissions.json
}

resource "aws_sns_topic" "error_alerts" {
  name = local.sns_topic_name
  tags = {
    Project = local.project_name
  }
}

resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.error_alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

resource "aws_lambda_function" "error_notifier" {
  function_name = local.lambda_function_name
  role          = aws_iam_role.lambda_role.arn
  filename      = data.archive_file.lambda_package.output_path
  handler       = "index.handler"
  runtime       = "nodejs20.x"
  timeout       = 10
  publish       = true

  environment {
    variables = {
      SNS_TOPIC_ARN = aws_sns_topic.error_alerts.arn
    }
  }

  tags = {
    Project = local.project_name
  }
}

# Dedicated log group for the Lambda to improve observability
resource "aws_cloudwatch_log_group" "lambda_logs" {
  name              = local.lambda_log_group_name
  retention_in_days = 30
  tags = {
    Project = local.project_name
  }
}

# resource "aws_lambda_permission" "allow_cw_alarm" {
#  statement_id  = "AllowExecutionFromCloudWatchAlarm"
#  action        = "lambda:InvokeFunction"
#  function_name = aws_lambda_function.error_notifier.function_name
#  principal     = "events.amazonaws.com"
#  source_arn    = aws_cloudwatch_metric_alarm.error_alarm.arn
#}


resource "aws_cloudwatch_metric_alarm" "error_alarm" {
  alarm_name          = "${local.project_name}-error-alarm"
  alarm_description   = "Triggers when ERROR logs are detected in /app/logs."
  comparison_operator = "GreaterThanOrEqualToThreshold"
  evaluation_periods  = 1
  datapoints_to_alarm = 1
  threshold           = 1
  treat_missing_data  = "notBreaching"

  metric_name = aws_cloudwatch_log_metric_filter.error_filter.metric_transformation[0].name
  namespace   = aws_cloudwatch_log_metric_filter.error_filter.metric_transformation[0].namespace
  statistic   = "Sum"
  period      = 60

  tags = {
    Project = local.project_name
  }
}

# EventBridge detects when the alarm enters the ALARM state
resource "aws_cloudwatch_event_rule" "alarm_state_change" {
  name        = "${var.project_name}-alarm-state-change"
  description = "Detects CloudWatch alarm state changes"

  event_pattern = jsonencode({
    source      = ["aws.cloudwatch"]
    detail-type = ["CloudWatch Alarm State Change"]
    resources   = [aws_cloudwatch_metric_alarm.error_alarm.arn]
    detail = {
      state = {
        value = ["ALARM"]
      }
    }
  })
}

# Send matching alarm events to Lambda
resource "aws_cloudwatch_event_target" "lambda_target" {
  rule      = aws_cloudwatch_event_rule.alarm_state_change.name
  target_id = "InvokeAlarmHandler"
  arn       = aws_lambda_function.error_notifier.arn
}

# Allow EventBridge to invoke Lambda
resource "aws_lambda_permission" "allow_eventbridge" {
  statement_id  = "AllowExecutionFromEventBridge"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.error_notifier.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.alarm_state_change.arn
}


