"""Generate a deterministic, synthetic e-commerce dataset as raw CSV files.

The output imitates what an online store's operational database and payment
provider would export: customers, products, orders, order line items and
payments. A few realistic data problems are added on purpose so the staging
layer has something to clean:

* duplicated order rows (the same order exported twice with a later _loaded_at)
* emails with mixed case and stray whitespace
* order statuses with inconsistent casing
* payment amounts stored in cents
* some products missing a category

Run:  python scripts/generate_data.py --out data/raw --seed 42
"""

from __future__ import annotations

import argparse
import csv
from dataclasses import dataclass
from datetime import date, datetime, timedelta
from decimal import ROUND_HALF_UP, Decimal
from pathlib import Path

import numpy as np

START_DATE = date(2025, 1, 1)
END_DATE = date(2026, 6, 30)

COUNTRIES = ["AM", "GE", "DE", "FR", "US", "GB", "PL", "NL"]
COUNTRY_WEIGHTS = [0.30, 0.10, 0.12, 0.08, 0.18, 0.10, 0.06, 0.06]
CHANNELS = ["organic", "paid_search", "social", "email", "referral"]
CHANNEL_WEIGHTS = [0.35, 0.25, 0.20, 0.12, 0.08]
CHANNEL_REPEAT_SHIFT = {
    "organic": 0.0,
    "paid_search": -0.15,
    "social": -0.35,
    "email": 0.35,
    "referral": 0.45,
}
CATEGORIES = {
    "Home": (15, 120),
    "Kitchen": (8, 90),
    "Electronics": (25, 400),
    "Books": (6, 40),
    "Beauty": (5, 60),
    "Sports": (12, 180),
}
PAYMENT_METHODS = ["card", "paypal", "bank_transfer", "gift_card"]
PAYMENT_WEIGHTS = [0.68, 0.20, 0.07, 0.05]
FIRST_NAMES = [
    "Anahit", "Aram", "Lilit", "Davit", "Mariam", "Tigran", "Sofia", "Lucas",
    "Emma", "Noah", "Mia", "Leon", "Nino", "Giorgi", "Zofia", "Jan", "Chloe",
    "Liam", "Olivia", "Karen", "Narek", "Ani", "Hugo", "Lena",
]
LAST_NAMES = [
    "Petrosyan", "Hakobyan", "Sargsyan", "Beridze", "Muller", "Martin", "Smith",
    "Kowalski", "de Vries", "Brown", "Grigoryan", "Avetisyan", "Schmidt",
    "Dubois", "Jones", "Nowak",
]


@dataclass(frozen=True)
class Tables:
    """Container for generated rows, one list of dicts per raw table."""

    customers: list[dict]
    products: list[dict]
    orders: list[dict]
    order_items: list[dict]
    payments: list[dict]


def _money(value: float | Decimal) -> float:
    """Round to cents the same way the warehouse does (half away from zero)."""
    return float(Decimal(str(value)).quantize(Decimal("0.01"), rounding=ROUND_HALF_UP))


def _random_date(rng: np.random.Generator, start: date, end: date) -> date:
    span = (end - start).days
    return start + timedelta(days=int(rng.integers(0, span + 1)))


def _ts(d: date, rng: np.random.Generator) -> datetime:
    return datetime(d.year, d.month, d.day) + timedelta(seconds=int(rng.integers(0, 86_400)))


def make_customers(rng: np.random.Generator, n: int) -> list[dict]:
    """Customers sign up across the whole period, slightly more in later months."""
    rows = []
    span = (END_DATE - START_DATE).days
    for i in range(1, n + 1):
        offset = int(span * rng.beta(1.3, 1.0))
        signup = START_DATE + timedelta(days=offset)
        first = rng.choice(FIRST_NAMES)
        last = rng.choice(LAST_NAMES)
        email = f"{first}.{last}{i}@example.com".replace(" ", "")
        if rng.random() < 0.15:
            email = f"  {email.upper()} "
        rows.append(
            {
                "customer_id": i,
                "first_name": first,
                "last_name": last,
                "email": email,
                "country_code": rng.choice(COUNTRIES, p=COUNTRY_WEIGHTS),
                "acquisition_channel": rng.choice(CHANNELS, p=CHANNEL_WEIGHTS),
                "created_at": _ts(signup, rng).isoformat(sep=" "),
            }
        )
    return rows


def make_products(rng: np.random.Generator, n: int) -> list[dict]:
    rows = []
    cats = list(CATEGORIES)
    for i in range(1, n + 1):
        cat = cats[i % len(cats)]
        low, high = CATEGORIES[cat]
        price = round(float(rng.uniform(low, high)), 2)
        cost = round(price * float(rng.uniform(0.45, 0.7)), 2)
        rows.append(
            {
                "product_id": i,
                "sku": f"SKU-{i:05d}",
                "product_name": f"{cat} item {i}",
                "category": "" if rng.random() < 0.04 else cat,
                "unit_price": price,
                "unit_cost": cost,
                "is_active": "true" if rng.random() > 0.08 else "false",
            }
        )
    return rows


def make_orders(
    rng: np.random.Generator, customers: list[dict], products: list[dict]
) -> tuple[list[dict], list[dict], list[dict]]:
    """Create orders, line items and payments that agree with each other."""
    orders: list[dict] = []
    items: list[dict] = []
    payments: list[dict] = []
    order_id = 0
    item_id = 0
    payment_id = 0
    prices = {p["product_id"]: p["unit_price"] for p in products}
    product_ids = np.array([p["product_id"] for p in products])
    # A few products sell much more than others.
    popularity = rng.pareto(1.6, len(product_ids)) + 0.1
    popularity = popularity / popularity.sum()

    for c in customers:
        signup = datetime.fromisoformat(c["created_at"]).date()
        if signup >= END_DATE:
            continue
        # Most customers buy once or twice, a minority become repeat buyers.
        n_orders = int(rng.choice([0, 1, 1, 1, 2, 2, 3, 4, 6, 9]))
        # Channels differ a bit: referral and email customers come back more,
        # social customers less. This gives the channel report something to show.
        shift = CHANNEL_REPEAT_SHIFT[c["acquisition_channel"]]
        if n_orders > 0 and rng.random() < abs(shift):
            n_orders = max(1, n_orders + (1 if shift > 0 else -1))
        for _ in range(n_orders):
            order_id += 1
            if rng.random() < 0.35:
                # First purchase often happens close to signup.
                order_day = min(signup + timedelta(days=int(rng.integers(0, 4))), END_DATE)
            else:
                order_day = _random_date(rng, signup, END_DATE)
            ordered_at = _ts(order_day, rng)
            if ordered_at < datetime.fromisoformat(c["created_at"]):
                ordered_at = datetime.fromisoformat(c["created_at"]) + timedelta(minutes=5)
            status = rng.choice(
                ["completed", "shipped", "cancelled", "returned", "pending"],
                p=[0.70, 0.12, 0.08, 0.05, 0.05],
            )
            # Older pending orders do not make sense, so they become completed.
            if status == "pending" and order_day < END_DATE - timedelta(days=10):
                status = "completed"
            raw_status = status.upper() if rng.random() < 0.1 else status
            n_lines = int(rng.choice([1, 1, 1, 2, 2, 3, 4]))
            chosen = rng.choice(product_ids, size=n_lines, replace=False, p=popularity)
            order_total = 0.0
            for pid in chosen:
                item_id += 1
                qty = int(rng.choice([1, 1, 1, 2, 3]))
                discount = float(rng.choice([0, 0, 0, 0.1, 0.2]))
                unit = prices[int(pid)]
                line = _money(Decimal(str(unit)) * qty * (1 - Decimal(str(discount))))
                order_total = _money(order_total + line)
                items.append(
                    {
                        "order_item_id": item_id,
                        "order_id": order_id,
                        "product_id": int(pid),
                        "quantity": qty,
                        "unit_price": unit,
                        "discount_pct": discount,
                    }
                )
            shipping = 0.0 if order_total >= 50 else 4.99
            loaded_at = ordered_at + timedelta(hours=int(rng.integers(1, 6)))
            orders.append(
                {
                    "order_id": order_id,
                    "customer_id": c["customer_id"],
                    "ordered_at": ordered_at.isoformat(sep=" "),
                    "status": raw_status,
                    "shipping_amount": shipping,
                    "_loaded_at": loaded_at.isoformat(sep=" "),
                }
            )
            # About 2% of orders are exported twice by the source system.
            if rng.random() < 0.02:
                dup = dict(orders[-1])
                dup["_loaded_at"] = (loaded_at + timedelta(days=1)).isoformat(sep=" ")
                orders.append(dup)

            if status in ("pending",):
                continue
            amount = _money(order_total + shipping)
            method = rng.choice(PAYMENT_METHODS, p=PAYMENT_WEIGHTS)
            # Some card orders are split: a gift card covers part of the total.
            if method == "card" and rng.random() < 0.06 and amount > 20:
                gift = round(min(15.0, amount / 2), 2)
                parts = [("gift_card", gift), ("card", round(amount - gift, 2))]
            else:
                parts = [(str(method), amount)]
            for m, amt in parts:
                payment_id += 1
                payments.append(
                    {
                        "payment_id": payment_id,
                        "order_id": order_id,
                        "payment_method": m,
                        "amount_cents": int(Decimal(str(amt)) * 100),
                        "paid_at": (ordered_at + timedelta(minutes=int(rng.integers(1, 30)))).isoformat(
                            sep=" "
                        ),
                        "payment_status": "refunded" if status in ("cancelled", "returned") else "success",
                    }
                )
    return orders, items, payments


def generate(seed: int, n_customers: int, n_products: int) -> Tables:
    rng = np.random.default_rng(seed)
    customers = make_customers(rng, n_customers)
    products = make_products(rng, n_products)
    orders, items, payments = make_orders(rng, customers, products)
    return Tables(customers, products, orders, items, payments)


def write_csv(rows: list[dict], path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as fh:
        writer = csv.DictWriter(fh, fieldnames=list(rows[0].keys()))
        writer.writeheader()
        writer.writerows(rows)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--out", type=Path, default=Path("data/raw"))
    parser.add_argument("--seed", type=int, default=42)
    parser.add_argument("--customers", type=int, default=3000)
    parser.add_argument("--products", type=int, default=150)
    args = parser.parse_args()

    tables = generate(args.seed, args.customers, args.products)
    for name in ("customers", "products", "orders", "order_items", "payments"):
        rows = getattr(tables, name)
        write_csv(rows, args.out / f"raw_{name}.csv")
        print(f"wrote {len(rows):>6} rows to {args.out / f'raw_{name}.csv'}")


if __name__ == "__main__":
    main()
