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

## Work items

| # | Item | Status |
|---|---|---|
| 0 | Assignment scope | ✅ |
| 1 | Environment definitions | ⏳ |
| 2 | Release path | ⏳ |
| 3 | Compatible database change (`delivery_zone`) | ⏳ |
| 4 | Worker shutdown and retries | ⏳ |
| 5 | Diagnostics | ⏳ |
| 6 | Backup, restore and maintenance | ⏳ |
