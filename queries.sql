-- =====================================================
-- Food Delivery Platform - Business Analysis Queries
-- =====================================================
-- Organized by difficulty/technique to showcase range:
-- basic aggregation -> joins -> window functions -> CTEs
-- =====================================================


-- ---------------------------------------------------
-- 1. BASIC AGGREGATION
-- ---------------------------------------------------

-- 1.1 Total revenue, order count, and average order value (delivered orders only)
SELECT
    COUNT(*)                       AS total_orders,
    ROUND(SUM(total_amount), 2)    AS total_revenue,
    ROUND(AVG(total_amount), 2)    AS avg_order_value
FROM orders
WHERE order_status = 'Delivered';

-- 1.2 Order status breakdown
SELECT
    order_status,
    COUNT(*) AS orders,
    ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM orders), 2) AS pct_of_total
FROM orders
GROUP BY order_status
ORDER BY orders DESC;

-- 1.3 Revenue by city
SELECT
    c.city,
    COUNT(o.order_id)              AS orders,
    ROUND(SUM(o.total_amount), 2)  AS revenue
FROM orders o
JOIN customers c ON c.customer_id = o.customer_id
WHERE o.order_status = 'Delivered'
GROUP BY c.city
ORDER BY revenue DESC;


-- ---------------------------------------------------
-- 2. JOINS
-- ---------------------------------------------------

-- 2.1 Top 10 restaurants by revenue, with cuisine and city
SELECT
    r.name,
    r.cuisine_type,
    r.city,
    COUNT(o.order_id)              AS total_orders,
    ROUND(SUM(o.total_amount), 2)  AS revenue
FROM orders o
JOIN restaurants r ON r.restaurant_id = o.restaurant_id
WHERE o.order_status = 'Delivered'
GROUP BY r.restaurant_id
ORDER BY revenue DESC
LIMIT 10;

-- 2.2 Best-selling menu items (by quantity sold) across the platform
SELECT
    mi.item_name,
    mi.category,
    SUM(oi.quantity)                       AS units_sold,
    ROUND(SUM(oi.quantity * oi.item_price), 2) AS revenue
FROM order_items oi
JOIN menu_items mi ON mi.item_id = oi.item_id
JOIN orders o ON o.order_id = oi.order_id
WHERE o.order_status = 'Delivered'
GROUP BY mi.item_name, mi.category
ORDER BY units_sold DESC
LIMIT 10;

-- 2.3 Delivery partners with their average delivery time and rating
SELECT
    dp.name,
    dp.vehicle_type,
    dp.city,
    COUNT(o.order_id)                          AS deliveries_completed,
    ROUND(AVG(o.delivery_time_minutes), 1)     AS avg_delivery_minutes,
    ROUND(AVG(r.delivery_rating), 2)           AS avg_delivery_rating
FROM orders o
JOIN delivery_partners dp ON dp.partner_id = o.partner_id
LEFT JOIN ratings r ON r.order_id = o.order_id
WHERE o.order_status = 'Delivered'
GROUP BY dp.partner_id
HAVING deliveries_completed >= 20
ORDER BY avg_delivery_rating DESC
LIMIT 10;


-- ---------------------------------------------------
-- 3. SUBQUERIES
-- ---------------------------------------------------

-- 3.1 Customers who haven't ordered in the last 60 days (of the dataset's max date)
--     but had ordered at least once before that — i.e. at-risk / churn-prone customers
SELECT
    c.customer_id,
    c.name,
    c.city,
    MAX(o.order_datetime) AS last_order_date
FROM customers c
JOIN orders o ON o.customer_id = c.customer_id
GROUP BY c.customer_id
HAVING MAX(o.order_datetime) < (
    SELECT DATE(MAX(order_datetime), '-60 days') FROM orders
)
ORDER BY last_order_date;

-- 3.2 Restaurants whose average order value is above the platform-wide average
SELECT
    r.name,
    r.cuisine_type,
    ROUND(AVG(o.total_amount), 2) AS avg_order_value
FROM orders o
JOIN restaurants r ON r.restaurant_id = o.restaurant_id
WHERE o.order_status = 'Delivered'
GROUP BY r.restaurant_id
HAVING avg_order_value > (
    SELECT AVG(total_amount) FROM orders WHERE order_status = 'Delivered'
)
ORDER BY avg_order_value DESC;


-- ---------------------------------------------------
-- 4. WINDOW FUNCTIONS
-- ---------------------------------------------------

-- 4.1 Rank restaurants by revenue within each city
SELECT *
FROM (
    SELECT
        r.city,
        r.name,
        ROUND(SUM(o.total_amount), 2) AS revenue,
        RANK() OVER (PARTITION BY r.city ORDER BY SUM(o.total_amount) DESC) AS city_rank
    FROM orders o
    JOIN restaurants r ON r.restaurant_id = o.restaurant_id
    WHERE o.order_status = 'Delivered'
    GROUP BY r.restaurant_id
)
WHERE city_rank <= 3
ORDER BY city, city_rank;

-- 4.2 Running (cumulative) monthly revenue trend
SELECT
    strftime('%Y-%m', order_datetime)  AS month,
    ROUND(SUM(total_amount), 2)        AS monthly_revenue,
    ROUND(SUM(SUM(total_amount)) OVER (ORDER BY strftime('%Y-%m', order_datetime)), 2) AS cumulative_revenue
FROM orders
WHERE order_status = 'Delivered'
GROUP BY month
ORDER BY month;

-- 4.3 Each customer's orders with a running spend total and order sequence number
SELECT
    customer_id,
    order_id,
    order_datetime,
    total_amount,
    ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_datetime) AS order_sequence,
    ROUND(SUM(total_amount) OVER (PARTITION BY customer_id ORDER BY order_datetime), 2) AS running_customer_spend
FROM orders
WHERE order_status = 'Delivered'
ORDER BY customer_id, order_datetime;

-- 4.4 Month-over-month revenue growth %
WITH monthly AS (
    SELECT
        strftime('%Y-%m', order_datetime) AS month,
        SUM(total_amount) AS revenue
    FROM orders
    WHERE order_status = 'Delivered'
    GROUP BY month
)
SELECT
    month,
    ROUND(revenue, 2) AS revenue,
    ROUND(revenue - LAG(revenue) OVER (ORDER BY month), 2) AS change_vs_prev_month,
    ROUND(100.0 * (revenue - LAG(revenue) OVER (ORDER BY month)) / LAG(revenue) OVER (ORDER BY month), 2) AS pct_growth
FROM monthly
ORDER BY month;


-- ---------------------------------------------------
-- 5. CTEs & MULTI-STEP ANALYSIS
-- ---------------------------------------------------

-- 5.1 RFM-style customer segmentation (Recency, Frequency, Monetary)
WITH customer_orders AS (
    SELECT
        customer_id,
        COUNT(*) AS frequency,
        ROUND(SUM(total_amount), 2) AS monetary,
        julianday((SELECT MAX(order_datetime) FROM orders)) - julianday(MAX(order_datetime)) AS recency_days
    FROM orders
    WHERE order_status = 'Delivered'
    GROUP BY customer_id
),
scored AS (
    SELECT
        customer_id,
        frequency,
        monetary,
        ROUND(recency_days, 0) AS recency_days,
        NTILE(4) OVER (ORDER BY recency_days ASC)  AS recency_score,   -- 4 = most recent
        NTILE(4) OVER (ORDER BY frequency DESC)    AS frequency_score, -- 4 = most frequent
        NTILE(4) OVER (ORDER BY monetary DESC)     AS monetary_score   -- 4 = highest spend
    FROM customer_orders
)
SELECT
    customer_id,
    frequency,
    monetary,
    recency_days,
    (recency_score + frequency_score + monetary_score) AS rfm_total_score,
    CASE
        WHEN (recency_score + frequency_score + monetary_score) >= 10 THEN 'Champion'
        WHEN (recency_score + frequency_score + monetary_score) >= 7  THEN 'Loyal'
        WHEN (recency_score + frequency_score + monetary_score) >= 4  THEN 'At Risk'
        ELSE 'Churned/Low Value'
    END AS segment
FROM scored
ORDER BY rfm_total_score DESC;

-- 5.2 Cuisine-level performance funnel: orders -> cancellation rate -> avg rating
WITH cuisine_orders AS (
    SELECT
        r.cuisine_type,
        o.order_id,
        o.order_status,
        o.total_amount
    FROM orders o
    JOIN restaurants r ON r.restaurant_id = o.restaurant_id
),
cuisine_ratings AS (
    SELECT
        r.cuisine_type,
        AVG(rt.restaurant_rating) AS avg_rating
    FROM ratings rt
    JOIN orders o ON o.order_id = rt.order_id
    JOIN restaurants r ON r.restaurant_id = o.restaurant_id
    GROUP BY r.cuisine_type
)
SELECT
    co.cuisine_type,
    COUNT(*) AS total_orders,
    ROUND(100.0 * SUM(CASE WHEN co.order_status = 'Cancelled' THEN 1 ELSE 0 END) / COUNT(*), 2) AS cancellation_rate_pct,
    ROUND(SUM(CASE WHEN co.order_status = 'Delivered' THEN co.total_amount ELSE 0 END), 2) AS delivered_revenue,
    ROUND(cr.avg_rating, 2) AS avg_restaurant_rating
FROM cuisine_orders co
JOIN cuisine_ratings cr ON cr.cuisine_type = co.cuisine_type
GROUP BY co.cuisine_type
ORDER BY delivered_revenue DESC;

-- 5.3 Peak ordering hours by day-of-week (heatmap-style data for a dashboard)
SELECT
    CASE CAST(strftime('%w', order_datetime) AS INTEGER)
        WHEN 0 THEN 'Sunday' WHEN 1 THEN 'Monday' WHEN 2 THEN 'Tuesday'
        WHEN 3 THEN 'Wednesday' WHEN 4 THEN 'Thursday' WHEN 5 THEN 'Friday'
        ELSE 'Saturday'
    END AS day_of_week,
    CAST(strftime('%H', order_datetime) AS INTEGER) AS hour_of_day,
    COUNT(*) AS orders
FROM orders
GROUP BY day_of_week, hour_of_day
ORDER BY orders DESC
LIMIT 15;

-- 5.4 Premium vs non-premium customer comparison
SELECT
    CASE WHEN c.is_premium = 1 THEN 'Premium' ELSE 'Regular' END AS customer_tier,
    COUNT(DISTINCT c.customer_id)                  AS customers,
    COUNT(o.order_id)                              AS total_orders,
    ROUND(COUNT(o.order_id) * 1.0 / COUNT(DISTINCT c.customer_id), 2) AS avg_orders_per_customer,
    ROUND(AVG(o.total_amount), 2)                  AS avg_order_value
FROM customers c
JOIN orders o ON o.customer_id = c.customer_id
WHERE o.order_status = 'Delivered'
GROUP BY customer_tier;

-- 5.5 Restaurants with declining rating trend (comparing first half vs second half of their reviews)
WITH ordered_ratings AS (
    SELECT
        r.restaurant_id,
        r.name,
        rt.restaurant_rating,
        ROW_NUMBER() OVER (PARTITION BY r.restaurant_id ORDER BY rt.rating_datetime) AS rn,
        COUNT(*) OVER (PARTITION BY r.restaurant_id) AS total_reviews
    FROM ratings rt
    JOIN orders o ON o.order_id = rt.order_id
    JOIN restaurants r ON r.restaurant_id = o.restaurant_id
),
halves AS (
    SELECT
        restaurant_id,
        name,
        AVG(CASE WHEN rn <= total_reviews / 2 THEN restaurant_rating END) AS first_half_avg,
        AVG(CASE WHEN rn >  total_reviews / 2 THEN restaurant_rating END) AS second_half_avg,
        total_reviews
    FROM ordered_ratings
    GROUP BY restaurant_id
    HAVING total_reviews >= 10
)
SELECT
    name,
    total_reviews,
    ROUND(first_half_avg, 2)  AS first_half_avg_rating,
    ROUND(second_half_avg, 2) AS second_half_avg_rating,
    ROUND(second_half_avg - first_half_avg, 2) AS rating_change
FROM halves
ORDER BY rating_change ASC
LIMIT 10;
