"""Business rules of orderline, kept free of database and network code.

Keeping the rules here makes them easy to test and easy to read.
"""

import csv
import io
from dataclasses import dataclass
from datetime import date

# Order status flow: received -> confirmed -> exported -> delivered
#                    received -> rejected (not enough stock)
RECEIVED = "received"
CONFIRMED = "confirmed"
REJECTED = "rejected"
EXPORTED = "exported"
DELIVERED = "delivered"

MAX_QTY_PER_LINE = 500


class OrderError(ValueError):
    """The order breaks a business rule. Shown to the restaurant."""


@dataclass(frozen=True)
class OrderLine:
    sku: str
    qty: int


def validate_order(delivery_date: date, lines: list[OrderLine], today: date) -> None:
    """Rules checked before an order is accepted."""
    if not lines:
        raise OrderError("An order needs at least one line.")
    if delivery_date <= today:
        raise OrderError("Delivery date must be after today.")
    seen = set()
    for line in lines:
        if line.qty < 1 or line.qty > MAX_QTY_PER_LINE:
            raise OrderError(f"Quantity for {line.sku} must be between 1 and {MAX_QTY_PER_LINE}.")
        if line.sku in seen:
            raise OrderError(f"{line.sku} appears twice; combine the lines.")
        seen.add(line.sku)


def decide_confirmation(lines: list[OrderLine], stock: dict[str, int]) -> tuple[str, str | None]:
    """Confirm the order only if every line can be served from stock.

    Returns (new_status, reason). The order is all-or-nothing: a partial
    delivery would surprise the restaurant.
    """
    for line in lines:
        available = stock.get(line.sku)
        if available is None:
            return REJECTED, f"Unknown product {line.sku}"
        if available < line.qty:
            return REJECTED, f"Not enough stock for {line.sku}"
    return CONFIRMED, None


EXPORT_COLUMNS = ["order_id", "customer", "city", "delivery_date", "sku", "qty"]


def build_export_csv(rows: list[dict]) -> str:
    """CSV for the logistics partner: one row per order line."""
    buffer = io.StringIO()
    writer = csv.DictWriter(buffer, fieldnames=EXPORT_COLUMNS)
    writer.writeheader()
    for row in rows:
        writer.writerow({column: row[column] for column in EXPORT_COLUMNS})
    return buffer.getvalue()
