# Create an SNS topic for notifications
resource "aws_sns_topic" "notification_topic" {
  name = "StepFunctionNotifications"
}

# Subscribe the email to the SNS topic
resource "aws_sns_topic_subscription" "email_subscription" {
  topic_arn = aws_sns_topic.notification_topic.arn
  protocol  = "email"
  endpoint  = "dataengineer3434@gmail.com"
}

locals {
  # SQL to run in Redshift after the Glue load. Replace with your own.
  post_load_sql = "SELECT count(*) from public.sales;"
}

# Create the Step Function
resource "aws_sfn_state_machine" "step_function" {
  name     = "RedshiftETLStateMachine"
  role_arn = aws_iam_role.step_function_role.arn

  definition = jsonencode({
    StartAt = "ReadFilterJob",
    States = {
      ReadFilterJob = {
        Type     = "Task",
        Resource = "arn:aws:states:::glue:startJobRun.sync",
        Parameters = {
          JobName   = aws_glue_job.redshift_glue_job.name
          Arguments = {
            "--db"       = aws_redshift_cluster.redshift_cluster.database_name
            "--user"     = jsondecode(data.aws_secretsmanager_secret_version.redshift_secret_version.secret_string)["username"]
            "--password" = jsondecode(data.aws_secretsmanager_secret_version.redshift_secret_version.secret_string)["password"]
            "--host"     = data.aws_redshift_cluster.redshift.endpoint
            "--port"     = "5439"
            "--bucket"   = aws_s3_bucket.my_bucket.id
            "--prefix"   = "data/"
            "--iam_role_arn" = aws_iam_role.redshift_role.arn
          }
        }
        Next = "ExecuteRedshiftSQL"
        Catch = [{
          ErrorEquals = ["States.TaskFailed"]
          Next        = "NotifyFailure"
          ResultPath  = "$.cause"
        }]
      },
      ExecuteRedshiftSQL = {
        Type     = "Task",
        Resource = "arn:aws:states:::aws-sdk:redshiftdata:executeStatement",
        Parameters = {
          ClusterIdentifier = aws_redshift_cluster.redshift_cluster.id
          Database          = aws_redshift_cluster.redshift_cluster.database_name
          SecretArn         = aws_secretsmanager_secret.redshift_secret.arn
          Sql               = local.post_load_sql
        }
        ResultPath = "$.sqlExecution"
        Next = "WaitForQuery"
        Catch = [{
          ErrorEquals = ["States.TaskFailed"],
          Next        = "NotifyFailure",
          ResultPath  = "$.cause"
        }]
      },
      WaitForQuery = {
        Type    = "Wait",
        Seconds = 5,
        Next    = "GetQueryStatus"
      },
      GetQueryStatus = {
        Type     = "Task",
        Resource = "arn:aws:states:::aws-sdk:redshiftdata:describeStatement",
        Parameters = {
          "Id.$" = "$.sqlExecution.Id"
        }
        ResultPath = "$.sqlStatus"
        Next = "QueryStatusChoice"
        Catch = [{
          ErrorEquals = ["States.TaskFailed"],
          Next        = "NotifyFailure",
          ResultPath  = "$.cause"
        }]
      },
      QueryStatusChoice = {
        Type = "Choice",
        Choices = [
          {
            Variable     = "$.sqlStatus.Status",
            StringEquals = "FINISHED",
            Next         = "GetQueryResult"
          },
          {
            Variable     = "$.sqlStatus.Status",
            StringEquals = "FAILED",
            Next         = "NotifyFailureStatus"
          },
          {
            Variable     = "$.sqlStatus.Status",
            StringEquals = "ABORTED",
            Next         = "NotifyFailureStatus"
          }
        ],
        Default = "WaitForQuery"
      },
      GetQueryResult = {
        Type     = "Task",
        Resource = "arn:aws:states:::aws-sdk:redshiftdata:getStatementResult",
        Parameters = {
          "Id.$" = "$.sqlStatus.Id"
        }
        ResultPath = "$.queryResult"
        Next = "CountTypeChoice"
        Catch = [{
          ErrorEquals = ["States.TaskFailed"],
          Next        = "NotifyFailure",
          ResultPath  = "$.cause"
        }]
      },
      CountTypeChoice = {
        Type = "Choice",
        Choices = [
          {
            Variable   = "$.queryResult.Records[0][0].longValue",
            IsPresent  = true,
            Next       = "NotifySuccessLong"
          },
          {
            Variable   = "$.queryResult.Records[0][0].stringValue",
            IsPresent  = true,
            Next       = "NotifySuccessString"
          }
        ],
        Default = "NotifySuccessRaw"
      },
      NotifySuccessLong = {
        Type     = "Task",
        Resource = "arn:aws:states:::sns:publish",
        Parameters = {
          TopicArn = aws_sns_topic.notification_topic.arn
          "Message.$" = "States.Format('ETL completed. Sales row count: {}', $.queryResult.Records[0][0].longValue)"
          Subject  = "Success: Redshift ETL Step Function"
        }
        End = true
      },
      NotifySuccessString = {
        Type     = "Task",
        Resource = "arn:aws:states:::sns:publish",
        Parameters = {
          TopicArn = aws_sns_topic.notification_topic.arn
          "Message.$" = "States.Format('ETL completed. Sales row count: {}', $.queryResult.Records[0][0].stringValue)"
          Subject  = "Success: Redshift ETL Step Function"
        }
        End = true
      },
      NotifySuccessRaw = {
        Type     = "Task",
        Resource = "arn:aws:states:::sns:publish",
        Parameters = {
          TopicArn = aws_sns_topic.notification_topic.arn
          "Message.$" = "States.Format('ETL completed. Query result: {}', States.JsonToString($.queryResult.Records))"
          Subject  = "Success: Redshift ETL Step Function"
        }
        End = true
      },
      NotifyFailure = {
        Type     = "Task",
        Resource = "arn:aws:states:::sns:publish",
        Parameters = {
          TopicArn = aws_sns_topic.notification_topic.arn
          "Message.$" = "$.cause"
          Subject  = "Failure: Redshift ETL Step Function"
        }
        End = true
      },
      NotifyFailureStatus = {
        Type     = "Task",
        Resource = "arn:aws:states:::sns:publish",
        Parameters = {
          TopicArn = aws_sns_topic.notification_topic.arn
          "Message.$" = "$.sqlStatus.Error"
          Subject  = "Failure: Redshift ETL Step Function"
        }
        End = true
      }
    }
  })
}

# IAM Role for Step Function
resource "aws_iam_role" "step_function_role" {
  name = "StepFunctionExecutionRole"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect = "Allow"
      Principal = { Service = "states.amazonaws.com" }
      Action = "sts:AssumeRole"
    }]
  })
}

# Attach policies to allow Step Function to trigger Glue and SNS
resource "aws_iam_policy_attachment" "step_function_glue_access" {
  name       = "StepFunctionGlueAccess"
  policy_arn = "arn:aws:iam::aws:policy/AWSGlueConsoleFullAccess"  # Fixed incorrect policy
  roles      = [aws_iam_role.step_function_role.name]
}

resource "aws_iam_policy_attachment" "step_function_sns_access" {
  name       = "StepFunctionSNSAccess"
  policy_arn = "arn:aws:iam::aws:policy/AmazonSNSFullAccess"
  roles      = [aws_iam_role.step_function_role.name]
}

# Allow Step Functions to call Redshift Data API and read Secrets
resource "aws_iam_policy_attachment" "step_function_redshift_data_access" {
  name       = "StepFunctionRedshiftDataAccess"
  policy_arn = "arn:aws:iam::aws:policy/AmazonRedshiftDataFullAccess"
  roles      = [aws_iam_role.step_function_role.name]
}

resource "aws_iam_policy_attachment" "step_function_secrets_access" {
  name       = "StepFunctionSecretsAccess"
  policy_arn = "arn:aws:iam::aws:policy/SecretsManagerReadWrite"
  roles      = [aws_iam_role.step_function_role.name]
}

# Output Step Function ARN
output "step_function_arn" {
  value = aws_sfn_state_machine.step_function.arn
}

# Output SNS Topic ARN
output "sns_topic_arn" {
  value = aws_sns_topic.notification_topic.arn
}
