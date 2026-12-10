# Access record

Which process needs which resource, and why. No secret values are kept here.
Policies are defined in `infra/modules/app-environment/main.tf`.

| Process | Resource | Actions | Why |
|---|---|---|---|
| API | Job queue | `sqs:SendMessage`, `sqs:GetQueueUrl` | Queue confirmation and export jobs |
| API | Secret `orderline/<env>/database-url` | `secretsmanager:GetSecretValue` | Connect to PostgreSQL |
| Worker | Job queue | `sqs:ReceiveMessage`, `sqs:DeleteMessage`, `sqs:ChangeMessageVisibility`, `sqs:GetQueueUrl` | Take jobs, remove finished ones, extend time for long jobs |
| Worker | Export bucket, prefix `exports/` | `s3:PutObject` | Store export files |
| Worker | Secret `orderline/<env>/database-url` | `secretsmanager:GetSecretValue` | Connect to PostgreSQL |

What is deliberately **not** granted:

- The API cannot read or delete jobs, and cannot touch the bucket.
- The worker cannot read or delete export files, only write new ones.
- Neither process can read the dead-letter queue. Engineers inspect it.

## Checking access

Access is checked with the identity the process will run as, not with an administrator account.
An administrator account would hide a missing permission until production.
In this practice setup LocalStack does not enforce IAM, so the policies are reviewed, not enforced.
