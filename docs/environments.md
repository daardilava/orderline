# Environments

Each environment is made of four kinds of parts. Keeping them apart means the same
build can run everywhere and only the environment-specific parts change.

| Part | What it is | Where it is defined |
|---|---|---|
| Application artifact | The built image the runtime executes | `ghcr.io/daardilava/orderline`, identified by digest (work item 2) |
| Configuration | Non-secret settings such as pool size or queue URL | `deploy/environments/<env>.yaml` (Helm values, rendered into a ConfigMap) |
| Secret reference | A pointer to a protected value, never the value | `orderline/<env>/database-url` in Secrets Manager, created by Terraform |
| Managed resources | Queue, dead-letter queue, export bucket, access policies | `infra/modules/app-environment` |

## Intended differences between test and prod

A difference listed here is on purpose. Any other difference found by
`scripts/check-drift.sh` is drift and must be explained before it is changed.

| Setting | test | prod | Why |
|---|---|---|---|
| Queue name | `orderline-test-jobs` | `orderline-jobs` | prod keeps the name it was created with by hand |
| Bucket name | `orderline-test-exports` | `orderline-exports` | same reason |
| Visibility timeout | 120 s | 120 s | same on purpose: test must show production retry timing (see F1) |
| Export retention | 7 days | 90 days | logistics may ask for older delivery lists; test files are throwaway |
| Secret recovery window | 0 days | 7 days | a deleted prod secret must be restorable |
| `DB_POOL_SIZE` | 3 | 5 | test runs a smaller database |
| API replicas | 1 | 2 | prod keeps serving while one pod restarts |
| Database | separate test database | production database | tests never touch real data |

## State

Practice setup: Terraform state is stored locally in each environment folder and ignored by git.
In a real AWS account it would live in an S3 bucket with state locking, one state per environment,
so two people cannot apply at the same time and test changes can never touch production state.

## What this practice setup leaves out

| Real AWS | Here | Why |
|---|---|---|
| Amazon RDS for PostgreSQL, with parameter group, backups and private subnets | PostgreSQL in Docker Compose (later in the cluster) | RDS is not in the free LocalStack edition |
| IAM roles assumed by the pods (IRSA on EKS) with the policies from this module attached | Policies are created; nothing enforces them | LocalStack does not enforce IAM by default |
| VPC, subnets, security groups | Not modelled | Out of scope for this assignment |
