# IAM Role for Lambda
resource "aws_iam_role" "lambda_role" {
  name = "lambda_s3_eventbridge_role"

  assume_role_policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Action": "sts:AssumeRole",
      "Principal": {
        "Service": "lambda.amazonaws.com"
      },
      "Effect": "Allow",
      "Sid": ""
    }
  ]
}
EOF
}

# IAM Policy for S3, EventBridge, and Glue
resource "aws_iam_policy" "lambda_policy" {
  name        = "lambda_s3_eventbridge_policy"
  description = "IAM policy for Lambda with S3 full access, EventBridge access, and Glue job trigger permission"

  policy = <<EOF
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": ["s3:*"],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": ["events:PutEvents"],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": ["glue:*"],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "logs:CreateLogGroup",
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ],
      "Resource": "arn:aws:logs:*:*:*"
    }
  ]
}
EOF
}

# Attach Policy to Role
resource "aws_iam_role_policy_attachment" "lambda_attach" {
  role       = aws_iam_role.lambda_role.name
  policy_arn = aws_iam_policy.lambda_policy.arn
}

# Lambda Function for Event Processing
resource "aws_lambda_function" "copyGitHubS3_lambda" {
  function_name = "copyGitHubS3_lambda"
  role          = aws_iam_role.lambda_role.arn
  handler       = "copyGitHubS3_lambda.lambda_handler"
  runtime       = "python3.8"
  timeout       = 900
  filename      = "copyGitHubS3_lambda.zip"
  source_code_hash = filebase64sha256("copyGitHubS3_lambda.zip")

  environment {
    variables = {
      EVENT_BUS_NAME = "default"
    }
  }
}

# Lambda Function to Trigger Glue Job
resource "aws_lambda_function" "launchCovid19GlueJob_lambda" {
  function_name   = "launchCovid19GlueJob_lambda"
  role            = aws_iam_role.lambda_role.arn
  handler         = "launchCovid19GlueJob_lambda.lambda_handler"
  runtime         = "python3.8"
  timeout         = 900
  filename        = "launchCovid19GlueJob_lambda.zip"
  source_code_hash = filebase64sha256("launchCovid19GlueJob_lambda.zip")
}

# EventBridge Rule to receive events
resource "aws_cloudwatch_event_rule" "lambda_event_rule" {
  name        = "lambda_event_rule"
  description = "Event Rule for Lambda"

  event_pattern = <<EOF
{
  "source": ["arn:aws:lambda:us-west-2:443370692694:function:copyGitHubS3"],
  "detail-type": ["Lambda Function Execution Status Change"],
  "detail": {
    "status": ["success"]
  }
}
EOF
}

# EventBridge Target to trigger Glue Job Lambda
resource "aws_cloudwatch_event_target" "glue_lambda_target" {
  rule      = aws_cloudwatch_event_rule.lambda_event_rule.name
  target_id = "launchCovid19GlueJob_lambda_target"
  arn       = aws_lambda_function.launchCovid19GlueJob_lambda.arn
}

# Permission for EventBridge to invoke Glue Job Lambda
resource "aws_lambda_permission" "eventbridge_glue_invoke" {
  statement_id  = "AllowEventBridgeGlueInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.launchCovid19GlueJob_lambda.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.lambda_event_rule.arn
}

# Lambda Function for Glue Job Completion Handling
resource "aws_lambda_function" "covid19GlueJobStatus_lambda" {
  function_name   = "covid19GlueJobStatus"
  role            = aws_iam_role.lambda_role.arn
  handler         = "covid19GlueJobStatus_lambda.lambda_handler"
  runtime         = "python3.8"
  timeout         = 900
  filename        = "covid19GlueJobStatus_lambda.zip"
  source_code_hash = filebase64sha256("covid19GlueJobStatus_lambda.zip")
}

# EventBridge Rule to trigger Lambda on Glue Job Completion
resource "aws_cloudwatch_event_rule" "glue_job_status_rule" {
  name        = "glue_job_status_rule"
  description = "Triggers when Glue job status is success"

  event_pattern = <<EOF
{
  "source": ["arn:aws:lambda:us-west-2:443370692694:function:launchCovid19GlueJob"],
  "detail-type": ["Lambda Function Execution Glue Job Status Check"],
  "detail": {
    "status": ["success"]
  }
}
EOF
}

# EventBridge Target to trigger Glue Job Completion Lambda
resource "aws_cloudwatch_event_target" "glue_job_completion_status" {
  rule      = aws_cloudwatch_event_rule.glue_job_status_rule.name
  target_id = "covid19GlueJobStatus_lambda"
  arn       = aws_lambda_function.covid19GlueJobStatus_lambda.arn
}

# Permission for EventBridge to invoke Glue Job Completion Lambda
resource "aws_lambda_permission" "eventbridge_glue_completion_invoke" {
  statement_id  = "AllowEventBridgeGlueCompletionInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.covid19GlueJobStatus_lambda.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.glue_job_status_rule.arn
}
