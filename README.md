# AWS CloudWatch Log Monitoring & Alerting System

## Project Summary
This project demonstrates an intermediate AWS observability pattern where application logs are streamed into CloudWatch Logs. When the service emits a line containing the keyword `ERROR`, a CloudWatch Metric Filter increments a custom metric. A CloudWatch Alarm subscribed to that metric invokes a Lambda function, which formats the alert and publishes it to an SNS topic that notifies subscribers by email.

## Architecture
```mermaid
flowchart LR
    A[Express App / Docker] -->|stdout| B[/CloudWatch Log Group<br>/app/logs/]
    B --> C{Metric Filter<br>pattern "ERROR"}
    C --> D[CloudWatch Metric<br>ErrorCount]
    D --> E[CloudWatch Alarm]
    E -->|Invoke| F[Lambda Error Notifier]
    F -->|Publish| G[SNS Topic<br>error-alerts-topic]
    G --> H[Email Subscriber]
```

## How the Stack Works
- **CloudWatch log monitoring**: Application logs are sent to the `/app/logs` log group (via ECS, EC2, or CloudWatch Agent shipping stdout). A metric filter watches for the literal string `ERROR`.
- **Lambda trigger**: The CloudWatch Alarm is configured with the Lambda ARN as its alarm action. Whenever the `ErrorCount` metric breaches the threshold, the alarm invokes the Lambda.
- **SNS alerts**: The Lambda uses the AWS SDK to publish a formatted message (alarm description, state, reason) to the `error-alerts-topic` SNS topic. Subscribers receive immediate email notifications.

## Tech Stack
- Node.js 20 + Express for the sample log-emitting API
- Docker & Docker Compose for containerized local runs
- Terraform (AWS provider v5) for IaC
- AWS services: CloudWatch Logs, Metric Filters, Alarms, Lambda, SNS, IAM

## Features
- Deterministic `/log/info` and `/log/error` endpoints for testing
- Production-ready Dockerfile and Compose stack
- Parameterized Terraform with email subscription support
- Lambda handler written in Node.js 20 runtime
- Opinionated logging (JSON-friendly, timestamped) ready for CloudWatch ingestion

## Prerequisites
- Node.js 20+ and npm
- Docker Desktop (with Compose v2)
- AWS CLI configured with credentials that can create IAM, Lambda, and SNS resources
- Terraform 1.6+ (recommended 1.9+)
- Verified email inbox for SNS subscriptions

## Environment Variables
Create an `env.local` (or export variables) based on `env.example`.

| Variable | Description | Default |
| --- | --- | --- |
| `PORT` | Port the Express server listens on | `3000` |
| `SERVICE_NAME` | Service identifier added to log lines | `log-writer` |
| `LOG_LEVEL` | Minimum log level (info/error) | `info` |
| `AWS_REGION` | Region for Lambda/SNS when running AWS SDK locally | `us-east-1` |
| `SNS_ALERT_EMAIL` | Used in README instructions to remind the operator of Terraform variable | _none_ |

Terraform-specific variables live in `terraform/variables.tf`. Provide values via `terraform.tfvars` or CLI flags (e.g., `-var="alert_email=joe@example.com"`).

## Local Setup
1. Clone or download this repository.
2. Install dependencies:
   ```bash
   npm install
   ```
3. Copy `env.example` to `env.local` (or `.env`) and adjust values:
   ```bash
   cp env.example env.local
   ```

## Running Locally (Node)
```bash
npm start
# or for live reload
npm run dev
```
Visit `http://localhost:3000/log/info` and `http://localhost:3000/log/error` to emit logs.

## Docker Usage
Build and run the containerized app:
```bash
docker build -t logs-app .
docker run -p 3000:3000 logs-app
```
Using Docker Compose (mirrors production env vars):
```bash
docker compose up --build
```

## Project Structure
```
.
├── Dockerfile
├── docker-compose.yml
├── env.example
├── package.json
├── server.js
├── terraform
│   ├── lambda
│   │   └── index.js
│   ├── main.tf
│   ├── outputs.tf
│   └── variables.tf
└── README.md
```

## Terraform Deployment Steps
1. Navigate to the IaC directory:
   ```bash
   cd terraform
   ```
2. Initialize modules/providers (downloads AWS provider):
   ```bash
   terraform init
   ```
3. Provide the required email address (must be verified after apply):
   ```bash
   terraform plan -var="alert_email=you@example.com"
   ```
4. Apply the infrastructure:
   ```bash
   terraform apply -var="alert_email=you@example.com"
   ```
5. Check your inbox for an AWS SNS confirmation email and click the confirmation link. The subscription remains pending until confirmed.

## Updating the SNS Email
- Update the `alert_email` variable (via `terraform.tfvars` or CLI flag) with the new address.
- Re-run `terraform apply` to create a new subscription.
- Confirm the new email in the SNS confirmation email.
- Optionally, remove old subscriptions from the AWS console or by editing Terraform state.

## Testing the Full Flow
1. Deploy infrastructure with Terraform and confirm the SNS subscription.
2. Ensure your compute platform (e.g., ECS task, EC2 instance, CW agent) is shipping stdout/stderr from the containerized app to the `/app/logs` CloudWatch log group. For local testing, you can run:
   ```bash
   aws logs put-log-events --log-group-name /app/logs --log-stream-name local-test --log-events timestamp=$(date +%s000),message="ERROR manual test"
   ```
3. Run the application locally or via Docker and hit the error endpoint:
   ```bash
   curl http://localhost:3000/log/error
   ```
4. Within ~1 minute, the CloudWatch Alarm should breach, invoke the Lambda, and send an email via SNS. Watch the Lambda log group `/aws/lambda/cloudwatch-log-monitor-alarm-handler` for troubleshooting.

## Deployment Considerations
- **Log Shipping**: For ECS/EKS, configure the awslogs log driver pointing to `/app/logs`. For EC2/Linux, install the CloudWatch Agent with the same log group.
- **Least Privilege**: IAM policies limit the Lambda to publishing only to the created SNS topic.
- **Retention**: Log groups default to 14 and 30 days but can be tuned via Terraform variables if desired.
- **Scaling**: The alarm threshold is `>=1` error per minute. Adjust `threshold`, `evaluation_periods`, and `datapoints_to_alarm` to match your SLA.

## Local Testing Instructions
- `curl http://localhost:3000/log/info` → emits `INFO` log.
- `curl http://localhost:3000/log/error` → emits `ERROR`, HTTP 500 response.
- Combine with CloudWatch Agent or `aws logs put-log-events` to simulate ingestion.

## Cleanup
```bash
cd terraform
terraform destroy -var="alert_email=you@example.com"
```
This removes the SNS topic, Lambda, IAM roles, log groups, and alarms created for the demo.

