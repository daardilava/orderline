"""End-to-end flow against a real PostgreSQL and an SQS/S3 endpoint.

Skipped unless DATABASE_URL, QUEUE_URL and EXPORT_BUCKET are set
(for example with `docker compose up` and `source .env.example`).
The database must be migrated and seeded.
"""

import json
import os
from datetime import date, timedelta

import boto3
import pytest

pytestmark = pytest.mark.skipif(
    not all(os.environ.get(name) for name in ("DATABASE_URL", "QUEUE_URL", "EXPORT_BUCKET")),
    reason="needs a running database and queue",
)


@pytest.fixture()
def client():
    from fastapi.testclient import TestClient

    from app.api import app

    with TestClient(app) as test_client:
        yield test_client


def drain_queue_once():
    """Run every queued job once, like the worker would."""
    from app.config import load_settings
    from app.infra import Queue, Storage, make_pool
    from app.worker import handle

    settings = load_settings()
    pool, queue, storage = make_pool(settings), Queue(settings), Storage(settings)
    try:
        while messages := queue.receive(wait_seconds=1):
            for msg in messages:
                handle(json.loads(msg["Body"]), pool, storage)
                queue.delete(msg["ReceiptHandle"])
    finally:
        pool.close()


def test_order_is_confirmed_and_exported(client):
    delivery = date.today() + timedelta(days=30)
    created = client.post(
        "/orders",
        json={"customer_id": 1, "delivery_date": str(delivery), "lines": [{"sku": "APL-12", "qty": 2}]},
    )
    assert created.status_code == 201
    order_id = created.json()["id"]
    assert client.get(f"/orders/{order_id}").json()["status"] == "received"

    drain_queue_once()
    assert client.get(f"/orders/{order_id}").json()["status"] == "confirmed"

    export = client.post("/exports", json={"delivery_date": str(delivery)}).json()
    drain_queue_once()
    result = client.get(f"/exports/{export['id']}").json()
    assert result["status"] == "done"
    assert client.get(f"/orders/{order_id}").json()["status"] == "exported"

    s3 = boto3.client("s3", region_name="eu-central-1", endpoint_url=os.environ.get("AWS_ENDPOINT_URL"))
    body = s3.get_object(Bucket=os.environ["EXPORT_BUCKET"], Key=result["object_key"])["Body"].read().decode()
    assert f"{order_id},Trattoria Sole" in body


def test_order_with_too_much_quantity_is_rejected_by_worker(client):
    delivery = date.today() + timedelta(days=31)
    created = client.post(
        "/orders",
        json={"customer_id": 2, "delivery_date": str(delivery), "lines": [{"sku": "OIL-05", "qty": 499}]},
    ).json()
    drain_queue_once()
    order = client.get(f"/orders/{created['id']}").json()
    assert order["status"] == "rejected"
    assert "OIL-05" in order["status_reason"]


def test_ready_when_database_and_queue_reachable(client):
    response = client.get("/readyz")
    assert response.status_code == 200
    assert response.json() == {"ready": True, "checks": {"database": "ok", "queue": "ok"}}


def test_version_reports_build(client):
    assert set(client.get("/version").json()) == {"version", "git_sha"}
