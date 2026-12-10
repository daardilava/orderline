# Current state (as found)

Written at the start of the assignment, before any change. It records what exists,
how it was built and the risks we see. Later work items refer back to this list.

## Components

| Part | What it is | Where its settings live today |
|---|---|---|
| Entry point | None yet; the API is reached directly | — |
| Web API | `app/api.py`, FastAPI, started by hand with `uvicorn` | Environment variables on the host |
| Worker | `app/worker.py`, one long-running process | Environment variables on the host |
| Database | PostgreSQL 16 | Created by hand; schema applied with `scripts/migrate.py` |
| Queue | SQS queue `orderline-jobs`, visibility timeout 30 s (120 s on production since an incident, see F1) | Created by hand (`scripts/setup-by-hand.sh`) |
| Object storage | S3 bucket `orderline-exports` | Created by hand (`scripts/setup-by-hand.sh`) |

## How a release happens today

A developer copies the code to the server and restarts the processes. There is no build
artifact, so nobody can say exactly which code is running.

## Findings

| # | Finding | Risk | Work item |
|---|---|---|---|
| F1 | Queue and bucket exist only as hand-run commands. During an incident, exports took longer than the queue's 30 s visibility timeout, so a second worker picked up the same export. Someone raised the timeout to 120 s in the console on production. The value is not written down anywhere. | A rebuilt environment would differ from production; the next change could silently undo the incident fix. | 1 |
| F2 | No CI and no versioned artifact. | Untested code reaches production; no reliable rollback target. | 2 |
| F3 | The schema has no `delivery_zone` yet. The logistics partner needs it. A first attempt made it required in one step. | Old application instances fail to write orders during the rollout. | 3 |
| F4 | The worker does not handle the stop signal and deletes the message only after the job. A job interrupted by a deploy runs again after 30 s. `confirm_order` does not check the current status, so stock can be reserved twice. | Wrong stock levels after deployments. | 4 |
| F5 | The API commits the order before sending the queue message. If the process dies in between, the order stays `received`. | Orders silently never confirmed. Not fixed in this assignment (application change), but it will be made visible by monitoring. | 5 |
| F6 | No metrics, no request IDs, plain `print` logs. `/healthz` does not check dependencies. | Slow or failing requests cannot be investigated. | 5 |
| F7 | No backups have been tested. | Unknown recovery time after data loss. | 6 |

## Request and job types

| Name | Kind | Expected duration |
|---|---|---|
| `POST /orders`, `GET /orders/{id}` | Interactive | Milliseconds |
| `POST /exports`, `GET /exports/{id}` | Interactive (only queues work) | Milliseconds |
| `confirm_order` | Background job | Under a second |
| `export` | Background job | Seconds to minutes, grows with the number of orders |

Keeping these apart matters for monitoring: a slow export must not look like a slow interactive service.
