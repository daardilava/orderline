from datetime import date

import pytest

from app import orders
from app.orders import OrderError, OrderLine

TODAY = date(2026, 12, 10)
TOMORROW = date(2026, 12, 11)


def test_valid_order_passes():
    orders.validate_order(TOMORROW, [OrderLine("TOM-10", 5)], today=TODAY)


@pytest.mark.parametrize(
    "delivery_date, lines, message",
    [
        (TOMORROW, [], "at least one line"),
        (TODAY, [OrderLine("TOM-10", 1)], "after today"),
        (TOMORROW, [OrderLine("TOM-10", 0)], "between 1 and"),
        (TOMORROW, [OrderLine("TOM-10", 501)], "between 1 and"),
        (TOMORROW, [OrderLine("TOM-10", 1), OrderLine("TOM-10", 2)], "appears twice"),
    ],
)
def test_invalid_orders_are_refused(delivery_date, lines, message):
    with pytest.raises(OrderError, match=message):
        orders.validate_order(delivery_date, lines, today=TODAY)


def test_confirmed_when_all_lines_in_stock():
    status, reason = orders.decide_confirmation([OrderLine("A", 2), OrderLine("B", 1)], {"A": 2, "B": 9})
    assert (status, reason) == (orders.CONFIRMED, None)


def test_rejected_when_one_line_short():
    status, reason = orders.decide_confirmation([OrderLine("A", 2), OrderLine("B", 10)], {"A": 2, "B": 9})
    assert status == orders.REJECTED
    assert "B" in reason


def test_rejected_when_product_unknown():
    status, _ = orders.decide_confirmation([OrderLine("X", 1)], {})
    assert status == orders.REJECTED


def test_export_csv_has_header_and_one_row_per_line():
    rows = [
        {
            "order_id": 1,
            "customer": "Trattoria Sole",
            "city": "Frankfurt am Main",
            "delivery_date": TOMORROW,
            "sku": "TOM-10",
            "qty": 3,
        },
    ]
    text = orders.build_export_csv(rows)
    assert text.splitlines() == [
        "order_id,customer,city,delivery_date,sku,qty",
        "1,Trattoria Sole,Frankfurt am Main,2026-12-11,TOM-10,3",
    ]
