# Runbook: release path

**Applies to:** work item 2. **Risk:** low for building; deploying is covered in [deployment.md](deployment.md).

## The rule

Build once, then promote. The image that passed the tests is the image that runs in test and in prod.
It is never rebuilt for another environment, because a rebuild can pull different dependencies
and would no longer be the tested artifact.

## What CI does on every push

| Job | What it checks |
|---|---|
| `test` | Lint, unit tests, and the end-to-end flow (order → confirm → export) against PostgreSQL and LocalStack |
| `build` | Builds the image once, then `scripts/smoke-test.sh` runs **that image**: migrations shipped in it, `/readyz` green, `/version` reports this commit, one order confirmed by the worker |

On `main` the build job also publishes the image and writes a **release record**.

## Identify a build

Tags can be moved; digests cannot. Deployments refer to the digest:

```
ghcr.io/daardilava/orderline@sha256:...
```

The tag `<version>-<short sha>` (for example `1.8.0-5999bb8`) is only for people to read.

The release record (job summary and the `release-record-*` artifact of the workflow run) links:
version, git commit, image tag, image digest, the checks that passed and the workflow run.

## Which build is running?

```bash
curl https://<host>/version      # {"version": "1.8.0", "git_sha": "..."}
```

The commit can be looked up in the release record to find the digest and the checks that passed.

## When the build fails

| Failing step | Look at |
|---|---|
| Lint | Run `ruff check . && ruff format --check .` locally |
| Tests | The failing test name; run `pytest -v` locally with `docker compose up` |
| Smoke test | The step output: it prints which stage failed and the worker log |

A failed build publishes nothing, so there is nothing to roll back.

## Open items

- Image vulnerability scanning is not yet in the pipeline.
- Images are not yet signed.
