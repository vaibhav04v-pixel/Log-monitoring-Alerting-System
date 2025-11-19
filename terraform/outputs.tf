output "sns_topic_arn" {
  description = "SNS topic ARN used for error alerts"
  value       = aws_sns_topic.error_alerts.arn
}

output "lambda_function_name" {
  description = "Name of the Lambda function invoked by the CloudWatch alarm"
  value       = aws_lambda_function.error_notifier.function_name
}

output "log_group_name" {
  description = "Primary application log group monitored by CloudWatch"
  value       = aws_cloudwatch_log_group.app_logs.name
}

