-- =====================================================
-- Food Delivery Platform - Database Schema
-- =====================================================
-- A relational schema modeling a food delivery service
-- (think Swiggy/Zomato/DoorDash style platform)
-- =====================================================

DROP TABLE IF EXISTS ratings;
DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS menu_items;
DROP TABLE IF EXISTS delivery_partners;
DROP TABLE IF EXISTS restaurants;
DROP TABLE IF EXISTS customers;

-- Customers who place orders
CREATE TABLE customers (
    customer_id     INTEGER PRIMARY KEY,
    name            TEXT NOT NULL,
    city            TEXT NOT NULL,
    signup_date     DATE NOT NULL,
    is_premium      INTEGER NOT NULL DEFAULT 0   -- 1 = subscribed to premium/loyalty plan
);

-- Restaurants listed on the platform
CREATE TABLE restaurants (
    restaurant_id   INTEGER PRIMARY KEY,
    name            TEXT NOT NULL,
    cuisine_type    TEXT NOT NULL,
    city            TEXT NOT NULL,
    avg_prep_time_minutes INTEGER NOT NULL,
    opened_date     DATE NOT NULL
);

-- Delivery partners (riders)
CREATE TABLE delivery_partners (
    partner_id      INTEGER PRIMARY KEY,
    name            TEXT NOT NULL,
    vehicle_type    TEXT NOT NULL,               -- bike, scooter, bicycle
    city            TEXT NOT NULL,
    joining_date    DATE NOT NULL
);

-- Menu items per restaurant
CREATE TABLE menu_items (
    item_id         INTEGER PRIMARY KEY,
    restaurant_id   INTEGER NOT NULL,
    item_name       TEXT NOT NULL,
    category        TEXT NOT NULL,               -- starter, main, dessert, beverage
    price           REAL NOT NULL,
    is_veg          INTEGER NOT NULL DEFAULT 1,
    FOREIGN KEY (restaurant_id) REFERENCES restaurants(restaurant_id)
);

-- Orders placed
CREATE TABLE orders (
    order_id        INTEGER PRIMARY KEY,
    customer_id     INTEGER NOT NULL,
    restaurant_id   INTEGER NOT NULL,
    partner_id      INTEGER,                     -- nullable: cancelled orders may have no rider assigned
    order_datetime  TEXT NOT NULL,                -- ISO datetime string
    delivery_time_minutes INTEGER,                -- NULL if cancelled
    order_status    TEXT NOT NULL,                -- delivered, cancelled, returned
    total_amount    REAL NOT NULL,
    discount_amount REAL NOT NULL DEFAULT 0,
    payment_method  TEXT NOT NULL,                -- UPI, card, cash, wallet
    FOREIGN KEY (customer_id) REFERENCES customers(customer_id),
    FOREIGN KEY (restaurant_id) REFERENCES restaurants(restaurant_id),
    FOREIGN KEY (partner_id) REFERENCES delivery_partners(partner_id)
);

-- Line items within each order
CREATE TABLE order_items (
    order_item_id   INTEGER PRIMARY KEY,
    order_id        INTEGER NOT NULL,
    item_id         INTEGER NOT NULL,
    quantity        INTEGER NOT NULL,
    item_price      REAL NOT NULL,                -- price at time of order
    FOREIGN KEY (order_id) REFERENCES orders(order_id),
    FOREIGN KEY (item_id) REFERENCES menu_items(item_id)
);

-- Post-delivery ratings/reviews
CREATE TABLE ratings (
    rating_id           INTEGER PRIMARY KEY,
    order_id            INTEGER NOT NULL UNIQUE,
    restaurant_rating   INTEGER NOT NULL,         -- 1-5
    delivery_rating     INTEGER NOT NULL,         -- 1-5
    rating_datetime      TEXT NOT NULL,
    FOREIGN KEY (order_id) REFERENCES orders(order_id)
);

-- Helpful indexes for query performance
CREATE INDEX idx_orders_customer ON orders(customer_id);
CREATE INDEX idx_orders_restaurant ON orders(restaurant_id);
CREATE INDEX idx_orders_partner ON orders(partner_id);
CREATE INDEX idx_orders_datetime ON orders(order_datetime);
CREATE INDEX idx_order_items_order ON order_items(order_id);
CREATE INDEX idx_menu_items_restaurant ON menu_items(restaurant_id);
