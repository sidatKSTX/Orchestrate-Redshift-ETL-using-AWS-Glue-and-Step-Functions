# Redshift ETL Step Function - Multi-User Automated Pipeline

## Project Overview

This project implements a fully automated ETL pipeline using AWS Step Functions to orchestrate data loading from S3 to Amazon Redshift. The pipeline includes error handling, monitoring, and email notifications.

### Architecture Components

- **S3 Bucket**: Stores CSV data files and Python ETL scripts
- **AWS Glue**: Executes Python scripts to load data into Redshift
- **Amazon Redshift**: Data warehouse for storing and querying sales data
- **Step Functions**: Orchestrates the entire ETL workflow
- **SNS**: Sends email notifications on success/failure
- **Secrets Manager**: Securely stores Redshift credentials
- **VPC**: Provides network isolation for Redshift cluster

## Multi-User Support

Each deployment automatically generates a unique 8-character postfix (e.g., `a1b2c3d4`) for all AWS resources, enabling multiple users to deploy simultaneously without conflicts.

### Resource Naming Convention
- S3 Bucket: `redshift-etl-{unique_postfix}`
- Redshift Cluster: `my-redshift-cluster-{unique_postfix}`
- Glue Job: `redshift-glue-job-{unique_postfix}`
- Step Function: `RedshiftETLStateMachine-{unique_postfix}`
- Database Table: `public.sales` (shared across deployments)

## Setup Instructions

1. **Copy the example variables file:**
   ```bash
   cp terraform.tfvars.example terraform.tfvars
   ```

2. **Edit terraform.tfvars with your configuration:**
   ```hcl
   region             = "us-east-1"
   notification_email = "your-email@example.com"
   database_name      = "mydatabase"
   master_username    = "adminuser"
   master_password    = "YourStrongPassword123!"
   ```

3. **Deploy your resources:**
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```
   
   Terraform will automatically handle dependencies and deploy all resources in the correct order.

## Step Function Workflow - Detailed Breakdown

The Step Function orchestrates a 7-step ETL process:

### 1. ReadFilterJob (Glue Job Execution)
- **Type**: Task
- **Purpose**: Triggers AWS Glue job to load CSV data from S3 to Redshift
- **Parameters**: Database credentials, S3 bucket location, IAM role
- **Next Step**: ExecuteRedshiftSQL (on success) or NotifyFailure (on error)
- **Error Handling**: Catches `States.TaskFailed` and routes to failure notification

### 2. ExecuteRedshiftSQL (Query Execution)
- **Type**: Task
- **Purpose**: Runs SQL query (`SELECT count(*) from public.sales`) to validate data load
- **Service**: Redshift Data API
- **Parameters**: Cluster ID, database name, secret ARN, SQL statement
- **Next Step**: WaitForQuery
- **Output**: Stores query execution ID in `$.sqlExecution`

### 3. WaitForQuery (Delay)
- **Type**: Wait
- **Purpose**: Waits 5 seconds before checking query status
- **Duration**: 5 seconds
- **Next Step**: GetQueryStatus
- **Reason**: Allows time for query to start execution

### 4. GetQueryStatus (Status Check)
- **Type**: Task
- **Purpose**: Checks the status of the SQL query execution
- **Service**: Redshift Data API (`describeStatement`)
- **Input**: Query execution ID from step 2
- **Output**: Stores status in `$.sqlStatus`
- **Next Step**: QueryStatusChoice

### 5. QueryStatusChoice (Decision Point)
- **Type**: Choice
- **Purpose**: Routes workflow based on query execution status
- **Conditions**:
  - `FINISHED` → GetQueryResult
  - `FAILED` → NotifyFailureStatus
  - `ABORTED` → NotifyFailureStatus
  - Default → WaitForQuery (retry)

### 6. GetQueryResult (Result Retrieval)
- **Type**: Task
- **Purpose**: Retrieves the actual query results (row count)
- **Service**: Redshift Data API (`getStatementResult`)
- **Input**: Query execution ID
- **Output**: Stores results in `$.queryResult`
- **Next Step**: NotifySuccessRaw

### 7. Success Notification

#### NotifySuccessRaw
- **Type**: Task
- **Purpose**: Sends success email with raw query results
- **Message**: "ETL completed. Query result: {raw_data}"
- **End**: true

### 8. Failure Notifications (2 variants)

#### NotifyFailure
- **Type**: Task
- **Purpose**: Sends failure email for general errors
- **Message**: Error cause from caught exception
- **Subject**: "Failure: Redshift ETL Step Function"
- **End**: true

#### NotifyFailureStatus
- **Type**: Task
- **Purpose**: Sends failure email for SQL execution errors
- **Message**: SQL error details from `$.sqlStatus.Error`
- **Subject**: "Failure: Redshift ETL Step Function"
- **End**: true

## Data Flow

1. **CSV files** stored in S3 bucket under `data/` prefix
2. **Glue job** reads CSV files and loads into `public.sales` table
3. **Step Function** validates data load with count query
4. **SNS notification** confirms success with row count or reports failure

## Monitoring & Alerts

- **Email Notifications**: Automatic success/failure alerts
- **Step Function Console**: Visual workflow execution tracking
- **CloudWatch Logs**: Detailed execution logs for troubleshooting

## Execution

1. Navigate to Step Functions in AWS Console
2. Find your state machine: `RedshiftETLStateMachine-{your_postfix}`
3. Click "Start execution"
4. Monitor progress through the visual workflow
5. Check email for completion notification

## Cleanup

```bash
terraform destroy -auto-approve
```

Each deployment is completely isolated, so destroying one won't affect others.