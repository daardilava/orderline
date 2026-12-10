# Assignment scope: orderline platform work

> A practice assignment. The client and its data are fictional; the engineering problems are real.

## 1. Context

**Client:** Rheinfrisch Großhandel GmbH (fictional), a food wholesaler in Frankfurt am Main.
Restaurants in the Rhein-Main area order supplies through a web application called **orderline**.

**What the application does today**

| Flow | Type | What happens |
|---|---|---|
| Place an order | Interactive request | A restaurant sends `POST /orders`. The API saves the order and queues a confirmation job. |
| Check an order | Interactive request | `GET /orders/{id}` returns the order and its status. |
| Confirm an order | Background job | The worker checks stock and marks the order `confirmed`. |
| Export deliveries | Long-running request + job | The logistics team asks for `POST /exports?date=…`. The worker builds a CSV of all orders for that day and stores it in object storage. |

**Order status:** `received → confirmed → exported → delivered` (or `rejected`).

**Components:** HTTPS entry point, web API, background worker, PostgreSQL database, message queue, object storage.

**Current problems reported by the client**

1. The environments were set up by hand. Nobody is sure what production contains. During an incident, the queue's visibility timeout was raised in the console because long exports were running twice.
2. Releases are built and copied manually. It is not possible to say which build runs in production.
3. The logistics partner needs a new `delivery_zone` on every order. A first attempt made the field required and broke orders during the rollout.
4. During deployments some confirmation jobs are lost or run twice.
5. Users say the app is "sometimes slow", but the average latency chart looks fine.

## 2. Repositories and environments

| Item | Value |
|---|---|
| Repository | `orderline` (this repository) |
| Environments | `dev` (local, Docker Compose), `test` and `prod` (Kubernetes namespaces on a local `kind` cluster, AWS services simulated with LocalStack) |
| Cloud region modelled | `eu-central-1` (Frankfurt) |

## 3. Work items

| # | Change | How it will be checked |
|---|---|---|
| 1 | **Environment definitions.** Describe test and prod in Terraform. Keep configuration, secret references and managed resources separate. Bring the console-only queue setting into code. Document every intended difference between environments. | `terraform plan` shows no unexplained difference. Access is tested with the application's own identity, not an admin account. |
| 2 | **Release path.** Build the image once in CI, identify it by digest and promote the same digest from test to prod. Keep a release record. | The digest running in prod matches the tested digest. A smoke request exercises the database and the queue. |
| 3 | **Compatible database change.** Add `delivery_zone` in three releases (1.8 → 1.9 → 2.0) so old and new versions can run at the same time. | CI runs old and new versions against the same schema, including jobs queued by the old version. The rollback boundary is recorded. |
| 4 | **Worker shutdown and retries.** Workers finish or return their current job when stopped. Repeated jobs do not create duplicate effects. | An interruption test stops a worker during a job; the job is completed exactly once. |
| 5 | **Diagnostics.** Separate interactive and export latency, show p95/p99 with request counts, track queue age and failed attempts, propagate request IDs, keep customer data out of logs. | Three simulated incidents can be investigated and repeated by another engineer from the written notes. |
| 6 | **Operations.** Backup with a tested restore, and a maintenance list of components, versions and certificate expiry dates. | A restore into a fresh database succeeds and is timed. |

## 4. Out of scope

- Rewriting business logic, queries or the user interface beyond what an item above names.
- 24/7 incident cover. Support hours would be agreed separately.
- Real customer data. All data is generated.

## 5. Deliverables

- Infrastructure, pipeline and deployment configuration in this repository.
- One operating note (runbook) for every change, in `docs/runbooks/`.
- An access record and a maintenance list, without secret values.
- A handover note summarising what changed, what was checked and what remains open.
