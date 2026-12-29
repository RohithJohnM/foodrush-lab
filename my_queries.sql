-- 24ADI008 Lab 1 · Exercise 2: my answers
-- Name:            Roll number:
-- Write each query under its heading, run it in psql or pgAdmin, and check it against the "Check" column of the manual.



-- Q1. Revenue and number of orders per restaurant (delivered orders only), highest revenue first
SELECT
    r.name AS restaurant,
    COUNT(*) AS orders,
    SUM(ot.order_amount) AS revenue
FROM restaurants AS r
JOIN order_totals AS ot
    ON ot.restaurant_id = r.restaurant_id
WHERE ot.status = 'DELIVERED'
GROUP BY r.restaurant_id, r.name
ORDER BY revenue DESC, r.name;


-- Q2. Customers with 20 or more delivered orders
SELECT
    c.customer_id,
    c.name,
    COUNT(*) AS delivered_orders
FROM customers AS c
JOIN orders AS o
    ON o.customer_id = c.customer_id
WHERE o.status = 'DELIVERED'
GROUP BY c.customer_id, c.name
HAVING COUNT(*) >= 20
ORDER BY delivered_orders DESC, c.customer_id;


-- Q3. Dishes that have never been ordered (LEFT JOIN anti-join)
SELECT
    d.dish_id,
    d.dish_name
FROM dishes AS d
LEFT JOIN order_items AS oi
    ON oi.dish_id = d.dish_id
WHERE oi.dish_id IS NULL
ORDER BY d.dish_id;


-- Q4. Average order value by customer segment (CTE)
WITH delivered_order_values AS (
    SELECT
        customer_id,
        order_amount
    FROM order_totals
    WHERE status = 'DELIVERED'
)
SELECT
    c.segment,
    COUNT(*) AS orders,
    ROUND(AVG(dov.order_amount)::numeric, 2) AS avg_order_value
FROM delivered_order_values AS dov
JOIN customers AS c
    ON c.customer_id = dov.customer_id
GROUP BY c.segment
ORDER BY avg_order_value DESC;


-- Q5. Top 2 dishes by quantity sold within each restaurant (RANK window function)
WITH dish_quantities AS (
    SELECT
        r.restaurant_id,
        r.name AS restaurant,
        d.dish_id,
        d.dish_name,
        SUM(oi.qty) AS qty_sold
    FROM restaurants AS r
    JOIN dishes AS d
        ON d.restaurant_id = r.restaurant_id
    JOIN order_items AS oi
        ON oi.dish_id = d.dish_id
    GROUP BY r.restaurant_id, r.name, d.dish_id, d.dish_name
), ranked_dishes AS (
    SELECT
        restaurant_id,
        restaurant,
        dish_name,
        qty_sold,
        RANK() OVER (
            PARTITION BY restaurant_id
            ORDER BY qty_sold DESC
        ) AS rnk
    FROM dish_quantities
)
SELECT
    restaurant,
    dish_name,
    rnk,
    qty_sold
FROM ranked_dishes
WHERE rnk <= 2
ORDER BY restaurant, rnk, dish_name;


-- Q6. Daily revenue with a running total (delivered orders only)
SELECT
    order_ts::date AS day,
    SUM(order_amount) AS revenue,
    SUM(SUM(order_amount)) OVER (
        ORDER BY order_ts::date
    ) AS running_revenue
FROM order_totals
WHERE status = 'DELIVERED'
GROUP BY order_ts::date
ORDER BY day;


-- Q7. Day-over-day change in order count (all orders)
WITH daily_orders AS (
    SELECT
        order_ts::date AS day,
        COUNT(*) AS orders
    FROM orders
    GROUP BY order_ts::date
), orders_with_previous_day AS (
    SELECT
        day,
        orders,
        LAG(orders) OVER (ORDER BY day) AS prev_day
    FROM daily_orders
)
SELECT
    day,
    orders,
    prev_day,
    orders - prev_day AS change
FROM orders_with_previous_day
ORDER BY day;


-- Q8. Delivery speed bands per vehicle type (delivered orders only)
SELECT
    r.vehicle AS vehicle_type,
    COUNT(*) FILTER (WHERE o.delivery_minutes <= 25) AS fast,
    COUNT(*) FILTER (WHERE o.delivery_minutes BETWEEN 26 AND 40) AS normal,
    COUNT(*) FILTER (WHERE o.delivery_minutes > 40) AS late,
    ROUND(AVG(o.delivery_minutes)::numeric, 1) AS avg_minutes
FROM orders AS o
JOIN riders AS r
    ON r.rider_id = o.rider_id
WHERE o.status = 'DELIVERED'
GROUP BY r.vehicle
ORDER BY avg_minutes, r.vehicle;


-- Q9. Delivered orders worth more than twice that customer's average delivered order value
SELECT
    ot.order_id,
    ot.customer_id,
    ot.order_amount
FROM order_totals AS ot
WHERE ot.status = 'DELIVERED'
  AND ot.order_amount > 2 * (
      SELECT AVG(ot2.order_amount)
      FROM order_totals AS ot2
      WHERE ot2.customer_id = ot.customer_id
        AND ot2.status = 'DELIVERED'
  )
ORDER BY ot.order_amount DESC, ot.order_id;


-- Q10. Revenue by city and cuisine, with city subtotals and grand total (ROLLUP)
SELECT
    r.city,
    r.cuisine,
    SUM(ot.order_amount) AS revenue
FROM restaurants AS r
JOIN order_totals AS ot
    ON ot.restaurant_id = r.restaurant_id
WHERE ot.status = 'DELIVERED'
GROUP BY ROLLUP (r.city, r.cuisine)
ORDER BY r.city NULLS LAST, r.cuisine NULLS LAST;


-- C1. Challenge: busiest hour on weekdays and weekends (all orders)
WITH hourly_orders AS (
    SELECT
        CASE
            WHEN EXTRACT(ISODOW FROM order_ts) IN (6, 7) THEN 'Weekend'
            ELSE 'Weekday'
        END AS day_type,
        EXTRACT(HOUR FROM order_ts)::integer AS hour,
        COUNT(*) AS orders
    FROM orders
    GROUP BY
        CASE
            WHEN EXTRACT(ISODOW FROM order_ts) IN (6, 7) THEN 'Weekend'
            ELSE 'Weekday'
        END,
        EXTRACT(HOUR FROM order_ts)::integer
), ranked_hours AS (
    SELECT
        day_type,
        hour,
        orders,
        RANK() OVER (PARTITION BY day_type ORDER BY orders DESC) AS rnk
    FROM hourly_orders
)
SELECT
    day_type,
    hour,
    orders
FROM ranked_hours
WHERE rnk = 1
ORDER BY day_type;


-- C2. Challenge: each rider's percentage share of all delivered orders
SELECT
    r.rider_id,
    r.name,
    COUNT(*) AS delivered_orders,
    ROUND(
        100.0 * COUNT(*) / SUM(COUNT(*)) OVER (),
        1
    ) AS share_pct
FROM orders AS o
JOIN riders AS r
    ON r.rider_id = o.rider_id
WHERE o.status = 'DELIVERED'
GROUP BY r.rider_id, r.name
ORDER BY delivered_orders DESC, r.rider_id;

