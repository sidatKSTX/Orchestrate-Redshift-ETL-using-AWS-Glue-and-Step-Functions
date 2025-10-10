# Redshift ETL Step Function - Multi-User Deployment Guide

## Prerequisites
✅ Terraform (latest version)  
✅ AWS CLI (configured with necessary permissions)  
✅ AWS Credentials (~/.aws/credentials or environment variables)

## Multi-User Setup
Each deployment creates resources with unique postfixes to avoid conflicts between users.

### Resource Naming Convention
All resources will have unique 8-character suffixes (e.g., `a1b2c3d4`):
- S3 Bucket: `redshift-etl-{unique_suffix}`
- Redshift Cluster: `my-redshift-cluster-{unique_suffix}`
- Glue Job: `redshift-glue-job-{unique_suffix}`
- Step Function: `RedshiftETLStateMachine-{unique_suffix}`

## Simple Deployment

### 1️⃣ Initialize Terraform
```bash
terraform init
```

### 2️⃣ Plan Deployment
```bash
terraform plan
```

### 3️⃣ Deploy All Resources
```bash
terraform apply
```

Terraform will automatically handle the dependency order and deploy all resources in the correct sequence.

## Console Verification

After deployment, verify resources in AWS Console:

1. **S3**: Look for bucket `redshift-etl-{your_suffix}`
2. **Redshift**: Find cluster `my-redshift-cluster-{your_suffix}`
3. **Glue**: Check job `redshift-glue-job-{your_suffix}`
4. **Step Functions**: Locate `RedshiftETLStateMachine-{your_suffix}`
5. **SNS**: Find topic `StepFunctionNotifications-{your_suffix}`

## Execution

1. Navigate to Step Functions in AWS Console
2. Find your state machine: `RedshiftETLStateMachine-{your_suffix}`
3. Click "Start execution"
4. Monitor the execution progress
5. Check SNS notifications for completion status

## Cleanup

To destroy all resources:
```bash
terraform destroy -auto-approve
```

Each user's resources are isolated, so destroying one deployment won't affect others.