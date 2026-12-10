# Runbook: environment definitions

**Applies to:** work item 1. **Risk:** medium (changes managed resources).
**Rollback:** revert the commit and apply again; data in queues and buckets is not touched by a revert.

## Before any apply

1. Check for drift: `./scripts/check-drift.sh <env>`.
   Exit 2 means the deployed resources differ from the code. Stop and find out why first.
   A manual change made during an incident may be a fix that must be kept.
2. Read the plan. It must not contain `destroy` or `must be replaced` for the queue or the bucket:
   replacing them loses queued jobs or export files.

## Create or update an environment

```bash
cd infra/environments/<env>
terraform init
terraform plan -out=<env>.plan     # read it
terraform apply <env>.plan
terraform output                   # values for deploy/environments/<env>.yaml
```

## Put the database URL into the secret

Terraform creates the secret but never its value, so the value is not in git or in the state.
An operator sets it once:

```bash
aws secretsmanager put-secret-value \
  --secret-id orderline/<env>/database-url \
  --secret-string 'postgresql://...'
```

Do not paste the value into tickets, chat or shell history files.

## A setting was changed by hand in the console

1. `./scripts/check-drift.sh <env>` shows the setting.
2. Ask who changed it and why (incident notes, team channel).
3. Decide:
   - **Keep it:** write the value in the code with a comment explaining why, then apply. The plan must then show no change.
   - **Undo it:** apply the code as it is. The plan shows the value going back.
4. Note the decision in the pull request.

Example: the production visibility timeout was raised from 30 s to 120 s during an incident (finding F1).
It was kept, and `infra/environments/prod/main.tf` now records it.

## Adopt a resource that was created by hand

Add an `import` block (see `infra/environments/prod/imports.tf`), run `terraform plan` and check it says
**import**, not **create**. Creating a new resource with the same name would fail or, worse, leave
the old one running unmanaged.
