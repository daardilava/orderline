"""Background worker: takes jobs from the queue and runs them.

Job types:
  confirm_order  check stock, reserve it and confirm or reject the order
  export         write the CSV of all confirmed orders for a delivery date

    python -m app.worker
"""

import json
from datetime import UTC, datetime

from app import orders
from app.config import load_settings
from app.infra import Queue, Storage, make_pool


def confirm_order(conn, order_id: int) -> None:
    with conn.transaction():
        order = conn.execute("SELECT id, status FROM orders WHERE id = %s", (order_id,)).fetchone()
        if order is None:
            return
        line_rows = conn.execute("SELECT sku, qty FROM order_lines WHERE order_id = %s", (order_id,)).fetchall()
        lines = [orders.OrderLine(sku=row["sku"], qty=row["qty"]) for row in line_rows]
        # FOR UPDATE locks the product rows so two workers cannot sell the same stock.
        stock_rows = conn.execute(
            "SELECT sku, stock FROM products WHERE sku = ANY(%s) FOR UPDATE",
            ([line.sku for line in lines],),
        ).fetchall()
        stock = {row["sku"]: row["stock"] for row in stock_rows}

        # Known issue (see docs/current-state.md): the status is not checked,
        # so a job that runs twice reserves the stock twice.
        status, reason = orders.decide_confirmation(lines, stock)
        if status == orders.CONFIRMED:
            for line in lines:
                conn.execute("UPDATE products SET stock = stock - %s WHERE sku = %s", (line.qty, line.sku))
        conn.execute(
            "UPDATE orders SET status = %s, status_reason = %s, updated_at = now() WHERE id = %s",
            (status, reason, order_id),
        )


def run_export(conn, storage: Storage, export_id: int) -> None:
    export = conn.execute("SELECT id, delivery_date FROM exports WHERE id = %s", (export_id,)).fetchone()
    if export is None:
        return
    rows = conn.execute(
        """
        SELECT o.id AS order_id, c.name AS customer, c.city, o.delivery_date, l.sku, l.qty
        FROM orders o
        JOIN customers c ON c.id = o.customer_id
        JOIN order_lines l ON l.order_id = o.id
        WHERE o.delivery_date = %s AND o.status IN ('confirmed', 'exported')
        ORDER BY o.id, l.sku
        """,
        (export["delivery_date"],),
    ).fetchall()
    key = f"exports/{export['delivery_date']}/export-{export_id}.csv"
    storage.put_text(key, orders.build_export_csv(rows))
    order_ids = sorted({row["order_id"] for row in rows})
    with conn.transaction():
        conn.execute(
            "UPDATE orders SET status = 'exported', updated_at = now() WHERE id = ANY(%s) AND status = 'confirmed'",
            (order_ids,),
        )
        conn.execute(
            "UPDATE exports SET status = 'done', object_key = %s, row_count = %s, finished_at = %s WHERE id = %s",
            (key, len(rows), datetime.now(UTC), export_id),
        )


def handle(message: dict, pool, storage: Storage) -> None:
    with pool.connection() as conn:
        if message["type"] == "confirm_order":
            confirm_order(conn, message["order_id"])
        elif message["type"] == "export":
            run_export(conn, storage, message["export_id"])
        else:
            raise ValueError(f"Unknown job type {message['type']}")


def main() -> None:
    settings = load_settings()
    pool = make_pool(settings)
    queue = Queue(settings)
    storage = Storage(settings)
    print("worker started", flush=True)
    # Known issue (see docs/current-state.md): no handling of the stop signal.
    # If the process is stopped during a job, the message comes back after the
    # queue's visibility timeout and the job runs again from the start.
    while True:
        for msg in queue.receive():
            job = json.loads(msg["Body"])
            handle(job, pool, storage)
            queue.delete(msg["ReceiptHandle"])
            print(f"done {job}", flush=True)


if __name__ == "__main__":
    main()
