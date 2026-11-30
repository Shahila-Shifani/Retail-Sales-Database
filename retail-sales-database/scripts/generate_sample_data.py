"""
Generates sql/03_insert_sample_data.sql.

The random seed is fixed, so running this script always produces the same
file. The generated SQL is committed to the repository, so you only need to
run this if you want to change the data volume or business rules.

Usage (from the project root):
    python3 scripts/generate_sample_data.py
"""
import random
from datetime import date, timedelta
from pathlib import Path

SEED = 20260101
N_CUSTOMERS = 160
N_ORDERS = 340
N_NEVER_ORDERED = 10                 # registered customers with no orders
ORDER_START = date(2025, 1, 1)
ORDER_END = date(2026, 6, 30)        # "data as of" date for the dataset
OPEN_ORDER_CUTOFF = date(2026, 5, 15)  # orders after this may still be open
REG_START = date(2024, 9, 1)
REG_END = date(2026, 6, 20)

rng = random.Random(SEED)

FIRST_NAMES = [
    "Nimal", "Kasun", "Chamara", "Dilshan", "Ruwan", "Sampath", "Tharindu", "Nuwan",
    "Isuru", "Lahiru", "Amal", "Buddhika", "Hasitha", "Janaka", "Prasad", "Roshan",
    "Sanjaya", "Dinesh", "Kumar", "Arjun", "Ayesha", "Nadeesha", "Sachini", "Thilini",
    "Dilani", "Madhavi", "Kavindi", "Hiruni", "Ishara", "Piumi", "Shanika", "Anushka",
    "Fathima", "Priya", "Lakshmi", "Nirmala", "Yasodha", "Menaka", "Chathurika", "Sewwandi",
]
LAST_NAMES = [
    "Perera", "Fernando", "Silva", "Jayawardena", "Bandara", "Wickramasinghe", "Gunasekara",
    "Rajapaksa", "Senanayake", "Dissanayake", "Herath", "Karunaratne", "Abeysekera",
    "Weerasinghe", "Samarasinghe", "Ratnayake", "Pathirana", "Amarasinghe", "Liyanage",
    "Gamage", "Mendis", "De Zoysa", "Ekanayake", "Tennakoon", "Kumarasinghe",
    "Sivakumar", "Rajendran", "Nadarajah", "Mohamed", "Rizwan", "Jayasuriya", "Wijesinghe",
]
CITIES = [
    ("Colombo", 30), ("Kandy", 13), ("Galle", 10), ("Negombo", 9), ("Gampaha", 8),
    ("Kurunegala", 7), ("Jaffna", 6), ("Matara", 6), ("Kalutara", 5), ("Ratnapura", 4),
    ("Anuradhapura", 4), ("Batticaloa", 3), ("Nuwara Eliya", 3), ("Trincomalee", 2),
]

# (name, category, list price in LKR, sales weight multiplier)
PRODUCTS = [
    ("Wireless Mouse", "Electronics", 3490, 1.0),
    ("Bluetooth Earbuds", "Electronics", 8990, 1.0),
    ("USB-C Charging Cable", "Electronics", 1290, 1.6),
    ("Power Bank 20000mAh", "Electronics", 6490, 1.0),
    ("Mechanical Keyboard", "Electronics", 14900, 0.7),
    ("27-inch Monitor", "Electronics", 54900, 0.35),
    ("Portable SSD 1TB", "Electronics", 28500, 0.5),
    ("Smart LED Bulb", "Electronics", 1590, 1.2),
    ("Electric Kettle 1.7L", "Home & Kitchen", 6900, 1.0),
    ("Rice Cooker 1.8L", "Home & Kitchen", 11500, 0.8),
    ("Non-Stick Frying Pan", "Home & Kitchen", 3200, 1.1),
    ("Stainless Steel Water Bottle", "Home & Kitchen", 1850, 1.4),
    ("Air Fryer 4L", "Home & Kitchen", 24900, 0.6),
    ("Cotton Bed Sheet Set", "Home & Kitchen", 5400, 0.9),
    ("Food Storage Container Set", "Home & Kitchen", 2650, 1.1),
    ("Blender 600W", "Home & Kitchen", 9800, 0.8),
    ("Men's Cotton T-Shirt", "Fashion", 1950, 1.6),
    ("Women's Linen Shirt", "Fashion", 3900, 1.2),
    ("Denim Jeans", "Fashion", 6500, 1.0),
    ("Canvas Sneakers", "Fashion", 7800, 0.9),
    ("Leather Wallet", "Fashion", 4200, 0.9),
    ("Cotton Sarong", "Fashion", 2800, 1.0),
    ("Backpack 15L", "Fashion", 5900, 0.9),
    ("Sunglasses", "Fashion", 3600, 0.8),
    ("Ceylon Black Tea 400g", "Grocery", 1250, 2.0),
    ("Coconut Oil 1L", "Grocery", 1650, 1.8),
    ("Basmati Rice 5kg", "Grocery", 2950, 1.6),
    ("Cashew Nuts 250g", "Grocery", 1850, 1.5),
    ("Ground Spice Mix 200g", "Grocery", 650, 1.8),
    ("Instant Coffee 200g", "Grocery", 1980, 1.3),
    ("Dark Chocolate 100g", "Grocery", 720, 1.5),
    ("Yoga Mat", "Sports & Outdoors", 4500, 0.9),
    ("Cricket Bat Kashmir Willow", "Sports & Outdoors", 12500, 0.6),
    ("Badminton Racket Set", "Sports & Outdoors", 6800, 0.8),
    ("Running Shoes", "Sports & Outdoors", 14900, 0.7),
    ("Dumbbell Set 10kg", "Sports & Outdoors", 8900, 0.7),
    ("Camping Torch", "Sports & Outdoors", 2100, 0.0),   # never sold
    ("Skipping Rope", "Sports & Outdoors", 950, 1.0),
    ("A4 Notebook Pack of 5", "Stationery & Office", 1450, 1.6),
    ("Gel Pen Box of 12", "Stationery & Office", 890, 1.6),
    ("Desk Organizer", "Stationery & Office", 2400, 0.9),
    ("Scientific Calculator", "Stationery & Office", 5200, 0.8),
    ("Whiteboard 60x90cm", "Stationery & Office", 6900, 0.0),  # never sold
    ("Highlighter Set", "Stationery & Office", 780, 1.4),
    ("Laptop Sleeve 15 inch", "Stationery & Office", 3400, 0.9),
]

STOCK_OVERRIDES = {"Portable SSD 1TB": 6, "Air Fryer 4L": 9, "27-inch Monitor": 4, "Camping Torch": 0}


def q(value):
    """Quote a value for a SQL literal."""
    if isinstance(value, (int, float)):
        return str(value)
    return "'" + str(value).replace("'", "''") + "'"


def weighted_choice(items):
    total = sum(w for _, w in items)
    r = rng.uniform(0, total)
    upto = 0
    for item, w in items:
        upto += w
        if r <= upto:
            return item
    return items[-1][0]


def rand_date(start, end):
    return start + timedelta(days=rng.randint(0, (end - start).days))


# ---------------------------------------------------------------- customers
customers = []
used_names, used_emails = set(), set()
while len(customers) < N_CUSTOMERS:
    first, last = rng.choice(FIRST_NAMES), rng.choice(LAST_NAMES)
    if (first, last) in used_names:
        continue
    used_names.add((first, last))
    base = f"{first}.{last}".lower().replace(" ", "")
    domain = rng.choice(["gmail.com", "gmail.com", "yahoo.com", "outlook.com", "hotmail.com"])
    email = f"{base}@{domain}"
    n = 1
    while email in used_emails:
        n += 1
        email = f"{base}{n}@{domain}"
    used_emails.add(email)
    customers.append({
        "id": len(customers) + 1, "first": first, "last": last, "email": email,
        "city": weighted_choice(CITIES), "reg": rand_date(REG_START, REG_END),
    })
customers.sort(key=lambda c: (c["reg"], c["id"]))      # IDs follow sign-up order
for i, c in enumerate(customers, start=1):
    c["id"] = i

# ----------------------------------------------------------------- products
products = []
for i, (name, cat, price, weight) in enumerate(PRODUCTS, start=1):
    stock = STOCK_OVERRIDES.get(name, rng.randint(25, 320))
    products.append({"id": i, "name": name, "cat": cat, "price": price,
                     "weight": weight, "stock": stock})

# ------------------------------------------------------------------- orders
never_ordered = set(rng.sample([c["id"] for c in customers], N_NEVER_ORDERED))
# per-customer activity so a minority of customers place repeat orders
activity = {c["id"]: rng.choice([1, 1, 1, 1, 2, 2, 3]) for c in customers}

month_weight = {1: 1.0, 2: 0.9, 3: 1.0, 4: 1.4, 5: 0.9, 6: 0.9,
                7: 1.0, 8: 1.0, 9: 1.0, 10: 1.1, 11: 1.3, 12: 1.7}
all_days = [ORDER_START + timedelta(days=d) for d in range((ORDER_END - ORDER_START).days + 1)]
day_weights = [month_weight[d.month] for d in all_days]
order_dates = sorted(rng.choices(all_days, weights=day_weights, k=N_ORDERS))


def pick_status(d):
    if d > OPEN_ORDER_CUTOFF:
        return weighted_choice([("Pending", 35), ("Shipped", 45), ("Completed", 10), ("Cancelled", 10)])
    return weighted_choice([("Completed", 84), ("Cancelled", 10), ("Returned", 6)])


orders, details = [], []
has_ordered = set()
sellable = [(p, p["weight"]) for p in products if p["weight"] > 0]
for oid, d in enumerate(order_dates, start=1):
    # Customers who have not ordered yet are more likely to place their first order.
    eligible = [(c, activity[c["id"]] * (6 if c["id"] not in has_ordered else 1))
                for c in customers if c["reg"] <= d and c["id"] not in never_ordered]
    cust = weighted_choice(eligible)
    has_ordered.add(cust["id"])
    orders.append({"id": oid, "cust": cust["id"], "date": d, "status": pick_status(d)})

    n_lines = weighted_choice([(1, 35), (2, 30), (3, 20), (4, 10), (5, 5)])
    chosen = []
    while len(chosen) < n_lines:
        p = weighted_choice(sellable)
        if p not in chosen:
            chosen.append(p)
    for p in chosen:
        max_qty = 5 if p["price"] < 2000 else 3 if p["price"] < 10000 else 1
        qty = weighted_choice([(i, w) for i, w in zip(range(1, 6), [62, 25, 9, 3, 1]) if i <= max_qty])
        price = p["price"]
        if rng.random() < 0.12:                         # occasional promotional price
            price = round(price * rng.choice([0.95, 0.90, 0.85]), 2)
        details.append({"id": len(details) + 1, "order": oid, "product": p["id"],
                        "qty": qty, "price": price})

# --------------------------------------------------------------- sanity checks
assert len(customers) >= 150 and len(products) >= 40
assert len(orders) >= 300 and len(details) >= 600, (len(orders), len(details))
reg = {c["id"]: c["reg"] for c in customers}
assert all(o["date"] >= reg[o["cust"]] for o in orders)

# ------------------------------------------------------------------ write SQL
def insert_block(table, columns, rows, chunk=40):
    out = []
    for i in range(0, len(rows), chunk):
        part = rows[i:i + chunk]
        out.append(f"INSERT INTO {table} ({', '.join(columns)}) VALUES")
        out.append(",\n".join("    (" + ", ".join(q(v) for v in r) + ")" for r in part) + ";\n")
    return "\n".join(out)


lines = [
    "-- 03_insert_sample_data.sql",
    "-- Generated by scripts/generate_sample_data.py (seed %d). Do not edit by hand;" % SEED,
    "-- change the generator and re-run it instead.",
    "--",
    f"-- Contents: {len(customers)} customers, {len(products)} products, "
    f"{len(orders)} orders, {len(details)} order detail rows.",
    "-- Order dates run from %s to %s. Prices are in Sri Lankan rupees (LKR)." % (ORDER_START, ORDER_END),
    "-- Run 02_create_tables.sql first. Running this script twice will fail on",
    "-- duplicate keys; re-run 02_create_tables.sql to reset.",
    "",
    "USE retail_data_warehouse;",
    "",
    "START TRANSACTION;",
    "",
    "-- customers",
    insert_block("customers", ["customer_id", "first_name", "last_name", "email", "city", "registration_date"],
                 [(c["id"], c["first"], c["last"], c["email"], c["city"], str(c["reg"])) for c in customers]),
    "-- products",
    insert_block("products", ["product_id", "product_name", "category", "price", "stock_quantity"],
                 [(p["id"], p["name"], p["cat"], "%.2f" % p["price"], p["stock"]) for p in products]),
    "-- orders",
    insert_block("orders", ["order_id", "customer_id", "order_date", "order_status"],
                 [(o["id"], o["cust"], str(o["date"]), o["status"]) for o in orders]),
    "-- order_details",
    insert_block("order_details", ["order_detail_id", "order_id", "product_id", "quantity", "unit_price"],
                 [(d["id"], d["order"], d["product"], d["qty"], "%.2f" % d["price"]) for d in details]),
    "COMMIT;",
    "",
]
# Decimal values were passed as strings above; unquote them for DECIMAL columns.
text = "\n".join(lines)
import re
text = re.sub(r"'(\d+\.\d{2})'", r"\1", text)
out = Path(__file__).resolve().parent.parent / "sql" / "03_insert_sample_data.sql"
out.write_text(text, encoding="utf-8")
print(f"Wrote {out}: {len(customers)} customers, {len(products)} products, "
      f"{len(orders)} orders, {len(details)} order details")
