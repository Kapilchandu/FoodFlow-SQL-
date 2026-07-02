"""
Generates realistic synthetic data for the food delivery SQL project
and loads it into a SQLite database (food_delivery.db).
"""
import sqlite3
import random
from datetime import datetime, timedelta
from faker import Faker

random.seed(42)
fake = Faker()
Faker.seed(42)

DB_PATH = "food_delivery.db"
SCHEMA_PATH = "schema.sql"

N_CUSTOMERS = 500
N_RESTAURANTS = 60
N_PARTNERS = 80
N_ORDERS = 6000

CITIES = ["Hyderabad", "Bangalore", "Mumbai", "Delhi", "Pune", "Chennai"]
CUISINES = ["North Indian", "South Indian", "Chinese", "Italian", "Fast Food",
            "Biryani", "Desserts", "Continental", "Street Food", "Healthy"]
VEHICLES = ["Bike", "Scooter", "Bicycle"]
CATEGORIES = ["Starter", "Main Course", "Dessert", "Beverage"]
PAYMENT_METHODS = ["UPI", "Card", "Cash", "Wallet"]
STATUS_WEIGHTS = [("Delivered", 0.88), ("Cancelled", 0.08), ("Returned", 0.04)]

ITEM_NAMES = {
    "Starter": ["Paneer Tikka", "Spring Rolls", "Chicken 65", "Veg Manchurian", "Momos", "Garlic Bread"],
    "Main Course": ["Butter Chicken", "Veg Biryani", "Chicken Biryani", "Masala Dosa", "Margherita Pizza",
                    "Pasta Alfredo", "Dal Makhani", "Fried Rice", "Kadai Paneer", "Chole Bhature"],
    "Dessert": ["Gulab Jamun", "Chocolate Brownie", "Ice Cream", "Rasmalai", "Tiramisu"],
    "Beverage": ["Cold Coffee", "Masala Chai", "Fresh Lime Soda", "Mango Lassi", "Iced Tea"],
}

def weighted_choice(weighted):
    items, weights = zip(*weighted)
    return random.choices(items, weights=weights, k=1)[0]

def random_date(start, end):
    delta = end - start
    return start + timedelta(days=random.randint(0, delta.days))

def main():
    conn = sqlite3.connect(DB_PATH)
    cur = conn.cursor()
    with open(SCHEMA_PATH) as f:
        cur.executescript(f.read())

    signup_start = datetime(2023, 1, 1)
    signup_end = datetime(2026, 5, 1)
    order_start = datetime(2025, 7, 1)
    order_end = datetime(2026, 6, 30)

    # --- Customers ---
    customers = []
    for i in range(1, N_CUSTOMERS + 1):
        customers.append((
            i, fake.name(), random.choice(CITIES),
            random_date(signup_start, signup_end).date().isoformat(),
            1 if random.random() < 0.25 else 0
        ))
    cur.executemany("INSERT INTO customers VALUES (?,?,?,?,?)", customers)

    # --- Restaurants ---
    restaurants = []
    for i in range(1, N_RESTAURANTS + 1):
        restaurants.append((
            i, fake.company() + " " + random.choice(["Kitchen", "Restaurant", "Cafe", "Dine", "Eatery"]),
            random.choice(CUISINES), random.choice(CITIES),
            random.randint(15, 45),
            random_date(datetime(2018, 1, 1), datetime(2024, 1, 1)).date().isoformat()
        ))
    cur.executemany("INSERT INTO restaurants VALUES (?,?,?,?,?,?)", restaurants)

    # --- Delivery Partners ---
    partners = []
    for i in range(1, N_PARTNERS + 1):
        partners.append((
            i, fake.name(), random.choice(VEHICLES), random.choice(CITIES),
            random_date(datetime(2022, 1, 1), datetime(2026, 1, 1)).date().isoformat()
        ))
    cur.executemany("INSERT INTO delivery_partners VALUES (?,?,?,?,?)", partners)

    # --- Menu Items ---
    menu_items = []
    item_id = 1
    restaurant_items_map = {}
    for r in restaurants:
        rid = r[0]
        n_items = random.randint(8, 18)
        items_for_r = []
        for _ in range(n_items):
            category = random.choice(CATEGORIES)
            name = random.choice(ITEM_NAMES[category])
            price = round(random.uniform(80, 450) if category == "Main Course" else random.uniform(40, 250), 2)
            is_veg = 1 if random.random() < 0.55 else 0
            menu_items.append((item_id, rid, name, category, price, is_veg))
            items_for_r.append((item_id, price))
            item_id += 1
        restaurant_items_map[rid] = items_for_r
    cur.executemany("INSERT INTO menu_items VALUES (?,?,?,?,?,?)", menu_items)

    # --- Orders + Order Items + Ratings ---
    orders = []
    order_items = []
    ratings = []
    order_item_id = 1
    rating_id = 1

    # give customers varying activity levels (some power users, some one-timers) - realistic skew
    customer_weights = [random.paretovariate(1.5) for _ in customers]

    for order_id in range(1, N_ORDERS + 1):
        cust = random.choices(customers, weights=customer_weights, k=1)[0]
        cust_id, _, cust_city, _, _ = cust
        city_restaurants = [r for r in restaurants if r[3] == cust_city]
        if not city_restaurants:
            city_restaurants = restaurants
        rest = random.choice(city_restaurants)
        rid = rest[0]

        status = weighted_choice(STATUS_WEIGHTS)
        odt = random_date(order_start, order_end)
        # bias toward lunch (12-14) and dinner (19-22) hours
        hour = random.choices(
            list(range(24)),
            weights=[1,1,1,1,1,1,2,3,4,5,6,9,10,7,4,3,3,4,7,10,9,6,3,2]
        )[0]
        odt = odt.replace(hour=hour, minute=random.randint(0, 59))

        partner = random.choice([p for p in partners if p[3] == cust_city] or partners)
        partner_id = partner[0] if status != "Cancelled" else (partner[0] if random.random() < 0.3 else None)

        delivery_minutes = None
        if status == "Delivered":
            delivery_minutes = max(10, int(random.gauss(35, 12)))

        payment = random.choice(PAYMENT_METHODS)

        # pick 1-4 items from this restaurant's menu
        available_items = restaurant_items_map[rid]
        n_items = random.randint(1, 4)
        chosen = random.sample(available_items, min(n_items, len(available_items)))
        total = 0.0
        for iid, price in chosen:
            qty = random.randint(1, 3)
            order_items.append((order_item_id, order_id, iid, qty, price))
            total += price * qty
            order_item_id += 1

        discount = round(total * random.choice([0, 0, 0, 0.1, 0.15, 0.2]), 2)
        total_amount = round(total - discount, 2)

        orders.append((
            order_id, cust_id, rid, partner_id, odt.isoformat(sep=" "),
            delivery_minutes, status, total_amount, discount, payment
        ))

        if status == "Delivered" and random.random() < 0.65:
            ratings.append((
                rating_id, order_id,
                random.choices([5,4,3,2,1], weights=[45,30,15,7,3])[0],
                random.choices([5,4,3,2,1], weights=[40,32,17,7,4])[0],
                (odt + timedelta(hours=random.randint(1, 20))).isoformat(sep=" ")
            ))
            rating_id += 1

    cur.executemany("INSERT INTO orders VALUES (?,?,?,?,?,?,?,?,?,?)", orders)
    cur.executemany("INSERT INTO order_items VALUES (?,?,?,?,?)", order_items)
    cur.executemany("INSERT INTO ratings VALUES (?,?,?,?,?)", ratings)

    conn.commit()

    # quick sanity counts
    for table in ["customers", "restaurants", "delivery_partners", "menu_items", "orders", "order_items", "ratings"]:
        cur.execute(f"SELECT COUNT(*) FROM {table}")
        print(f"{table}: {cur.fetchone()[0]} rows")

    conn.close()

if __name__ == "__main__":
    main()
