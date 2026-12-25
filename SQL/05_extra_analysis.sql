-- =====================================================================
-- NORTHWIND TRADERS: SEVEN EXTRA ANALYSES (MySQL 8.0+)
-- Growth, price effect, new customers, employees, shippers, discounts, order size.
-- Run 02_data_cleaning.sql and 03_create_views.sql first.
-- =====================================================================
USE northwind;

-- ---------------------------------------------------------------------
-- X1. How has revenue grown over time when the same months are compared?
-- Answer: Comparing the same months, revenue more than doubled: January–May 1996 was 499,137
--         against 236,562 in 1995 (+111.0%). Almost all of the growth came from more orders
--         (+99.4%); the average order grew only 5.8%.
-- ---------------------------------------------------------------------
-- Revenue by month
SELECT DATE_FORMAT(MIN(OrderDate), '%Y-%m') AS month,
       OrderYear                             AS year,
       OrderMonth                            AS month_no,
       COUNT(*)                              AS orders,
       SUM(order_value)                      AS revenue,
       MIN(DAY(OrderDate))                   AS first_day,
       MAX(DAY(OrderDate))                   AS last_day
FROM v_orders
GROUP BY OrderYear, OrderMonth
ORDER BY OrderYear, OrderMonth;


-- ---------------------------------------------------------------------
-- X2. How much of the growth came from higher prices and how much from selling more?
-- Answer: Of the 262,576 revenue increase, about 18% (47,064) came from the May 1995 price
--         rise and 82% (215,511) from selling more and a different product mix. Units sold
--         rose 75.6% and revenue per unit 20.2% (from 22.71 to 27.30).
-- ---------------------------------------------------------------------
-- Units and revenue, January–May
SELECT o.OrderYear                                                AS year,
       SUM(d.Quantity)                                            AS units,
       SUM(d.LineRevenue)                                         AS revenue,
       SUM(d.Quantity * p.UnitPrice * (1 - d.Discount))           AS revenue_at_current_prices
FROM clean_orders o
JOIN clean_order_details d ON d.OrderID   = o.OrderID
JOIN clean_products      p ON p.ProductID = d.ProductID
WHERE o.OrderMonth BETWEEN 1 AND 5              -- January to May: complete in both years
  AND o.OrderYear IN (1995, 1996)
GROUP BY o.OrderYear
ORDER BY o.OrderYear;


-- ---------------------------------------------------------------------
-- X3. Did growth come from new customers or from existing customers buying more?
-- Answer: Existing customers drove the growth: in January–May their orders rose from 124 to
--         303, while orders from new customers fell from 30 to 4. 74 of the 89 customers (83%)
--         had placed their first order by March 1995; only 8 new customers arrived from July
--         1995 onwards.
-- ---------------------------------------------------------------------
-- Orders from new and existing customers
WITH f AS (
  SELECT CustomerID, MIN(OrderDate) AS first_order
  FROM v_orders
  GROUP BY CustomerID
)
SELECT v.OrderYear                                                   AS year,
       COUNT(*)                                                      AS orders,
       SUM(YEAR(f.first_order) =  v.OrderYear)                       AS orders_from_new_customers,
       SUM(YEAR(f.first_order) <  v.OrderYear)                       AS orders_from_existing_customers,
       COUNT(DISTINCT v.CustomerID)                                  AS active_customers
FROM v_orders v
JOIN f ON f.CustomerID = v.CustomerID
WHERE v.OrderMonth BETWEEN 1 AND 5                 -- January to May, comparable in both years
  AND v.OrderYear IN (1995, 1996)
GROUP BY v.OrderYear
ORDER BY v.OrderYear;

-- Cohorts
WITH f AS (
  SELECT CustomerID, MIN(OrderDate) AS first_order
  FROM v_orders
  GROUP BY CustomerID
)
SELECT CONCAT(YEAR(first_order), '-Q', QUARTER(first_order)) AS cohort,
       COUNT(*)                                              AS customers,
       SUM(EXISTS (SELECT 1 FROM v_orders o
                   WHERE o.CustomerID = f.CustomerID
                     AND o.OrderYear  = 1996))               AS still_ordering_1996
FROM f
GROUP BY cohort
ORDER BY cohort;


-- ---------------------------------------------------------------------
-- X4. How do employees perform in sales, compared fairly per active month?
-- Answer: Margaret Peacock leads on both measures: 232,891 in total and 10,126 per active
--         month. Normalising changes the middle of the ranking: Robert King moves above Laura
--         Callahan, and Steven Buchanan above Michael Suyama.
-- ---------------------------------------------------------------------
-- Employees
SELECT e.FullName, e.Title,
       COUNT(*)                                          AS orders,
       SUM(v.order_value)                                AS revenue,
       COUNT(DISTINCT DATE_FORMAT(v.OrderDate, '%Y-%m')) AS active_months
FROM v_orders v
JOIN clean_employees e ON e.EmployeeID = v.EmployeeID
GROUP BY e.FullName, e.Title
ORDER BY revenue DESC;


-- ---------------------------------------------------------------------
-- X5. Which shipper delivers fastest and most reliably, and at what freight cost?
-- Answer: Federal Shipping is the fastest and most reliable: 7.5 days on average and 3.6%
--         late. United Package carries the most orders (326) but is the slowest (9.2 days),
--         has the highest late rate (5.1%) and the highest average freight (86.64).
-- ---------------------------------------------------------------------
-- By shipper
SELECT s.CompanyName                       AS shipper,
       COUNT(*)                            AS orders,
       SUM(o.ShippedDate IS NOT NULL)      AS shipped_orders,
       SUM(o.DeliveryStatus = 'Late')      AS late_orders,
       ROUND(AVG(o.DaysToShip), 1)         AS avg_days_to_ship,
       SUM(o.Freight)                      AS total_freight,
       ROUND(AVG(o.Freight), 2)            AS avg_freight
FROM clean_orders o
JOIN clean_shippers s ON s.ShipperID = o.ShipVia
GROUP BY s.CompanyName
ORDER BY orders DESC;


-- ---------------------------------------------------------------------
-- X6. How much revenue is given away as discounts, and do discounted lines sell more?
-- Answer: Discounts gave away 88,666, which is 6.5% of gross sales of 1,354,459. 38.9% of
--         order lines (838 of 2,155) carry a discount, in fixed 5-point steps from 5% to 25%;
--         the 25% level gives away the most (32,980).
-- ---------------------------------------------------------------------
-- By discount level
SELECT CASE WHEN Discount IN (0, 0.05, 0.10, 0.15, 0.20, 0.25)
            THEN CONCAT(ROUND(Discount * 100), '%')
            ELSE 'Other (1–6%)' END                AS discount_level,
       COUNT(*)                                   AS order_lines,
       ROUND(AVG(Quantity), 2)                    AS avg_quantity,
       SUM(UnitPrice * Quantity)                  AS gross_value,
       SUM(UnitPrice * Quantity * Discount)       AS discount_given,
       SUM(LineRevenue)                           AS revenue
FROM clean_order_details
GROUP BY discount_level
ORDER BY MIN(CASE WHEN Discount IN (0, 0.05, 0.10, 0.15, 0.20, 0.25) THEN Discount ELSE 1 END);

-- With and without a discount
SELECT CASE WHEN Discount > 0 THEN 'With a discount' ELSE 'No discount' END AS line_type,
       COUNT(*)                AS order_lines,
       ROUND(AVG(Quantity), 2) AS avg_quantity
FROM clean_order_details
GROUP BY line_type
ORDER BY line_type;


-- ---------------------------------------------------------------------
-- X7. What does a typical order look like, and how much revenue comes from large orders?
-- Answer: The typical order is worth 943 (median), much less than the mean of 1,525: a few
--         very large orders pull the average up. Orders of 2,000 or more are only 22.3% of
--         orders but bring 58.2% of revenue.
-- ---------------------------------------------------------------------
-- Order value statistics
WITH r AS (
  SELECT order_value,
         ROW_NUMBER() OVER (ORDER BY order_value) AS rn,
         COUNT(*)     OVER ()                     AS n
  FROM v_orders
)
SELECT COUNT(*)                                                                AS orders,
       ROUND(MIN(order_value), 2)                                              AS min_value,
       ROUND(MAX(CASE WHEN rn <= CEIL(0.25*n) THEN order_value END), 2)        AS p25,
       ROUND(AVG(CASE WHEN rn IN (FLOOR((n+1)/2), CEIL((n+1)/2))
                      THEN order_value END), 2)                                AS median,
       ROUND(AVG(order_value), 2)                                              AS mean,
       ROUND(MAX(CASE WHEN rn <= CEIL(0.75*n) THEN order_value END), 2)        AS p75,
       ROUND(MAX(CASE WHEN rn <= CEIL(0.90*n) THEN order_value END), 2)        AS p90,
       ROUND(MAX(order_value), 2)                                              AS max_value
FROM r;

-- Orders by size
SELECT CASE WHEN order_value <  500 THEN '1: under 500'
            WHEN order_value < 1000 THEN '2: 500 to 999'
            WHEN order_value < 2000 THEN '3: 1,000 to 1,999'
            WHEN order_value < 5000 THEN '4: 2,000 to 4,999'
            ELSE '5: 5,000 and above' END    AS order_size,
       COUNT(*)                              AS orders,
       SUM(order_value)                      AS revenue,
       ROUND(AVG(line_count), 1)             AS avg_lines_per_order
FROM v_orders
GROUP BY order_size
ORDER BY order_size;
