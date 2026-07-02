# Food Delivery Platform — SQL Analysis Project

A self-contained SQL portfolio project modeling a food delivery service (Swiggy/Zomato/DoorDash-style), built to demonstrate schema design, realistic data generation, and business-focused SQL analysis.

## Why this project

Food delivery data mirrors a lot of real-world business analytics work: multiple related entities (customers, restaurants, riders, orders), messy realities (cancellations, missing riders, discounts), and genuinely useful questions to answer (churn, top performers, revenue trends). It's a good vehicle to show range — from basic aggregation to window functions and multi-step CTEs — on a domain anyone can understand at a glance.

## Schema

7 tables, normalized, with foreign keys and indexes on the columns that matter for query performance:

```
customers ─┐
           ├─< orders >─┬─ delivery_partners
restaurants┘            ├─< order_items >─ menu_items
                         └─< ratings
```

- **customers** — signup date, city, premium flag
- **restaurants** — cuisine, city, avg prep time
- **delivery_partners** — riders, vehicle type, city
- **menu_items** — per-restaurant menu with category/price
- **orders** — status (Delivered/Cancelled/Returned), payment method, discount, delivery time
- **order_items** — line items per order (many-to-many bridge)
- **ratings** — separate restaurant rating and delivery rating per order

See `schema.sql` for full DDL.

## Data

`generate_data.py` produces realistic synthetic data with intentional real-world messiness:
- 500 customers, 60 restaurants, 80 delivery partners, ~6,000 orders, ~15,000 order line items, ~3,500 ratings
- Skewed customer activity (a small set of power users, most customers order rarely) via a Pareto distribution
- Order status mix: ~88% delivered, ~8% cancelled, ~4% returned
- Time-of-day bias toward lunch and dinner hours
- Cancelled orders may have no assigned delivery partner (nullable FK, tests your JOIN handling)
- Not every delivered order gets rated (~65% do) — tests LEFT JOIN vs INNER JOIN choices

Run it yourself:
```bash
pip install faker
python3 generate_data.py
```
This builds `food_delivery.db` (SQLite) from `schema.sql` + generated data.

## Queries

`queries.sql` has 17 queries organized by technique, so a reader (or a recruiter skimming your repo) can see progression:

1. **Basic aggregation** — revenue, order status breakdown, revenue by city
2. **Joins** — top restaurants, best-selling items, delivery partner performance
3. **Subqueries** — at-risk/churn customers, above-average restaurants
4. **Window functions** — city-wise restaurant ranking, cumulative revenue, running customer spend, MoM growth %
5. **CTEs & multi-step analysis** — RFM customer segmentation, cuisine-level performance funnel, peak-hour heatmap data, premium vs regular comparison, restaurants with declining rating trends

The RFM segmentation (5.1) and the declining-rating-trend query (5.5) are the two I'd point to first in an interview — they show you can turn a business question into a multi-step SQL solution, not just fetch rows.

## How to run

```bash
python3 generate_data.py        # builds food_delivery.db
python3 -c "
import sqlite3
conn = sqlite3.connect('food_delivery.db')
print(conn.execute(open('queries.sql').read().split(';')[0]).fetchall())
"
```
Or open `food_delivery.db` directly in any SQLite client (DB Browser for SQLite, TablePlus, VS Code SQLite extension) and run `queries.sql` query-by-query.

## Putting this on your resume/GitHub

- Push this folder as its own repo: `schema.sql`, `generate_data.py`, `queries.sql`, `food_delivery.db`, this README
- One line for your resume: *"Designed a 7-table relational schema and wrote 15+ analytical SQL queries (window functions, CTEs, RFM segmentation) over a synthetic 6,000-order food delivery dataset."*
- If you want to go further: add a `results/` folder with 2-3 query outputs exported as CSV/screenshots, or wrap 2-3 queries in a small Streamlit/Flask dashboard — you already have Flask experience from QuakeGuard, so that's a natural next step and makes the project demo-able in an interview rather than just readable.

## Possible extensions
- Add a `promotions` table and analyze discount effectiveness
- Add geospatial delivery-distance data and analyze delivery time vs distance
- Convert schema to PostgreSQL and deploy on Supabase/Render for a live demo link
