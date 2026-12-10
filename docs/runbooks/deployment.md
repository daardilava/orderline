# Runbook: deploy, promote and roll back

**Applies to:** work item 2. **Risk:** medium (changes what serves users).

## How a release reaches production

```
ci (main)  ──▶ image published by digest + release record
deploy     ──▶ test: deploy ─▶ smoke test ─▶ prod: same digest ─▶ smoke test ─▶ promotion record
```

The deploy workflow runs after every successful `ci` run on `main`, or by hand
(Actions → deploy → Run workflow, optionally with a digest).

## What one deployment does (`scripts/deploy.sh <env> <digest>`)

1. Refuses anything that is not a digest. Tags are never deployed.
2. Helm runs the **migration job** from the new image first. If it fails, nothing else changes
   and the old version keeps serving.
3. New API pods start one at a time (`maxSurge: 1`, `maxUnavailable: 0`) and receive traffic
   only after `/readyz` passes. Old pods stop only when new ones are ready.
4. `--atomic`: if the release is not healthy within 5 minutes, Helm rolls it back by itself.
5. The script checks that the API and the worker run exactly the requested digest.

## Roll back by hand

```bash
helm -n <env> history orderline           # find the last good revision
helm -n <env> rollback orderline <rev> --wait
./scripts/smoke-cluster.sh <env>
```

**Before rolling back after a database change**, read the migration of the release being rolled back.
A rollback replaces the application, not the schema. The old version must be able to work with the new
schema; work item 3 shows how changes are made so that this holds.

## Checks after any deploy

| Check | How |
|---|---|
| Right build | `curl .../version` shows the commit of the release record |
| Ready | `curl .../readyz` returns `ready: true` |
| Real work | `./scripts/smoke-cluster.sh <env>`: one order reaches `confirmed` |
| Same artifact in test and prod | the promotion record in the workflow summary |

## Notes and trade-offs

- **Readiness checks the database and the queue.** If the database is down, all API pods become
  not ready and stop receiving traffic. That avoids a flood of errors, but a short database blip
  removes every pod at once. `failureThreshold: 3` with `periodSeconds: 5` tolerates about 15 seconds.
- **Liveness only checks the process**, never dependencies: restarting pods does not fix a broken database.
- **The worker has no probes yet.** It gets a heartbeat with the diagnostics work (work item 5), and
  proper stop handling with work item 4. Until then, a deploy can interrupt a job (finding F4).

## Practice setup vs real setup

| Here | Real account |
|---|---|
| test and prod are namespaces in one temporary kind cluster | separate clusters or accounts |
| prod deploys right after test passes | prod waits for an approval (GitHub environment with reviewers) |
| secrets created by `kubectl create secret` from the bootstrap script | synced from Secrets Manager (for example External Secrets Operator) |
| AWS credentials in a secret for LocalStack | pod IAM role (IRSA), no static keys |
