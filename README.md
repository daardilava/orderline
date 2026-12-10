# orderline

Platform engineering practice assignment: taking a small business application from a hand-built setup to reproducible environments, safe releases and useful diagnostics.

**Status:** work in progress. Start with [`SCOPE.md`](SCOPE.md), which describes the fictional client, the application and the agreed work items.

## The application

A food wholesaler in Frankfurt (fictional) takes orders from restaurants through **orderline**:

```
Restaurant ──HTTPS──▶ Web API ──▶ PostgreSQL
                         │
                         └──▶ Queue ──▶ Worker ──▶ PostgreSQL / object storage (CSV exports)
```

What was found at the start is recorded in [`docs/current-state.md`](docs/current-state.md).

## Run it locally

Requirements: Python 3.12+, Docker, AWS CLI.

```bash
docker compose up -d                       # PostgreSQL + LocalStack (SQS, S3)
set -a; source .env.example; set +a
pip install -r requirements-dev.txt
./scripts/setup-by-hand.sh                 # queue and bucket, the way the client did it
python scripts/migrate.py
psql "$DATABASE_URL" -f scripts/seed.sql   # demo customers and products

uvicorn app.api:app --port 8000            # terminal 1
python -m app.worker                       # terminal 2
```

Place an order:

```bash
curl -X POST localhost:8000/orders -H 'content-type: application/json' \
  -d '{"customer_id": 1, "delivery_date": "2027-01-15", "lines": [{"sku": "TOM-10", "qty": 4}]}'
curl localhost:8000/orders/1               # "received", then "confirmed" once the worker has run
```

Tests: `pytest` (the end-to-end tests run when the environment variables above are set).

## Work items

| # | Item | Status |
|---|---|---|
| 0 | Assignment scope | ✅ |
| – | Baseline application and current-state review | ✅ |
| 1 | Environment definitions ([docs](docs/environments.md)) | ✅ |
| 2 | Release path: build once, deploy with Helm, promote the same digest ([build](docs/runbooks/release-path.md), [deploy](docs/runbooks/deployment.md)) | ✅ |
| 3 | Compatible database change (`delivery_zone`) | ⏳ |
| 4 | Worker shutdown and retries | ⏳ |
| 5 | Diagnostics | ⏳ |
| 6 | Backup, restore and maintenance | ⏳ |
