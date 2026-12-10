"""Web API of orderline.

Interactive requests stay short: the API saves data and queues the slow
work (confirmation, exports) for the worker.

    uvicorn app.api:app --port 8000
"""

import os
from contextlib import asynccontextmanager
from datetime import date, datetime
from zoneinfo import ZoneInfo

from fastapi import FastAPI, HTTPException
from fastapi.responses import JSONResponse
from pydantic import BaseModel, Field

from app import orders
from app.config import load_settings
from app.infra import Queue, make_pool


class LineIn(BaseModel):
    sku: str
    qty: int


class OrderIn(BaseModel):
    customer_id: int
    delivery_date: date
    lines: list[LineIn] = Field(min_length=1)


class ExportIn(BaseModel):
    delivery_date: date


@asynccontextmanager
async def lifespan(app: FastAPI):
    settings = load_settings()
    app.state.pool = make_pool(settings)
    app.state.queue = Queue(settings)
    yield
    app.state.pool.close()


# The business runs on German time: "today" means today in Frankfurt.
BUSINESS_TZ = ZoneInfo("Europe/Berlin")

app = FastAPI(title="orderline", lifespan=lifespan)


@app.get("/healthz")
def healthz():
    """Liveness: the process is up. It does not check dependencies."""
    return {"status": "ok"}


@app.get("/readyz")
def readyz():
    """Readiness: can this instance serve requests? Checks the database and the queue.

    The runtime sends traffic only to ready instances, so a broken dependency
    takes the instance out of rotation instead of returning errors to users.
    """
    checks = {}
    try:
        with app.state.pool.connection(timeout=2) as conn:
            conn.execute("SELECT 1")
        checks["database"] = "ok"
    except Exception as error:  # any failure means not ready
        checks["database"] = f"failed: {type(error).__name__}"
    try:
        app.state.queue.check()
        checks["queue"] = "ok"
    except Exception as error:
        checks["queue"] = f"failed: {type(error).__name__}"
    ready = all(value == "ok" for value in checks.values())
    return JSONResponse({"ready": ready, "checks": checks}, status_code=200 if ready else 503)


@app.get("/version")
def version():
    """Which build is running. Values are baked into the image at build time."""
    return {
        "version": os.environ.get("APP_VERSION", "dev"),
        "git_sha": os.environ.get("GIT_SHA", "unknown"),
    }


@app.post("/orders", status_code=201)
def create_order(body: OrderIn):
    lines = [orders.OrderLine(sku=line.sku, qty=line.qty) for line in body.lines]
    try:
        orders.validate_order(body.delivery_date, lines, today=datetime.now(BUSINESS_TZ).date())
    except orders.OrderError as error:
        raise HTTPException(status_code=422, detail=str(error)) from error

    with app.state.pool.connection() as conn:
        customer = conn.execute("SELECT id FROM customers WHERE id = %s", (body.customer_id,)).fetchone()
        if customer is None:
            raise HTTPException(status_code=422, detail="Unknown customer.")
        with conn.transaction():
            order = conn.execute(
                "INSERT INTO orders (customer_id, delivery_date) VALUES (%s, %s) RETURNING id, status",
                (body.customer_id, body.delivery_date),
            ).fetchone()
            for line in lines:
                conn.execute(
                    "INSERT INTO order_lines (order_id, sku, qty) VALUES (%s, %s, %s)",
                    (order["id"], line.sku, line.qty),
                )

    # Known issue (see docs/current-state.md): if the process dies between the
    # commit above and this send, the order stays "received" forever.
    app.state.queue.send({"type": "confirm_order", "order_id": order["id"]})
    return {"id": order["id"], "status": order["status"]}


@app.get("/orders/{order_id}")
def get_order(order_id: int):
    with app.state.pool.connection() as conn:
        order = conn.execute(
            "SELECT id, customer_id, delivery_date, status, status_reason FROM orders WHERE id = %s",
            (order_id,),
        ).fetchone()
        if order is None:
            raise HTTPException(status_code=404, detail="Order not found.")
        order["lines"] = conn.execute(
            "SELECT sku, qty FROM order_lines WHERE order_id = %s ORDER BY sku", (order_id,)
        ).fetchall()
    return order


@app.post("/exports", status_code=202)
def create_export(body: ExportIn):
    with app.state.pool.connection() as conn:
        export = conn.execute(
            "INSERT INTO exports (delivery_date) VALUES (%s) RETURNING id, status",
            (body.delivery_date,),
        ).fetchone()
    app.state.queue.send({"type": "export", "export_id": export["id"]})
    return export


@app.get("/exports/{export_id}")
def get_export(export_id: int):
    with app.state.pool.connection() as conn:
        export = conn.execute(
            "SELECT id, delivery_date, status, object_key, row_count FROM exports WHERE id = %s",
            (export_id,),
        ).fetchone()
    if export is None:
        raise HTTPException(status_code=404, detail="Export not found.")
    return export
