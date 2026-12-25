-- =====================================================================
-- NORTHWIND: DATA-QUALITY CHECKS FOR THE `order details` TABLE (MySQL 8.0)
-- Read-only. The table name has a space, so it needs backticks.
-- Expected results are in the comments.
-- =====================================================================
USE northwind;

-- ---------------------------------------------------------------------
-- 1. ID COLUMNS: OrderID, ProductID
-- ---------------------------------------------------------------------
SELECT COUNT(*) - COUNT(DISTINCT OrderID, ProductID) AS duplicate_lines FROM `order details`;   -- 0

SELECT COUNT(*) AS lines_with_unknown_order FROM `order details` d
LEFT JOIN orders o ON d.OrderID = o.OrderID WHERE o.OrderID IS NULL;                            -- 0
SELECT COUNT(*) AS lines_with_unknown_product FROM `order details` d
LEFT JOIN products p ON d.ProductID = p.ProductID WHERE p.ProductID IS NULL;                    -- 0

-- Orders that have no lines at all (they would have no revenue)
SELECT COUNT(*) AS orders_without_lines FROM orders o
LEFT JOIN `order details` d ON o.OrderID = d.OrderID WHERE d.OrderID IS NULL;                   -- 0

SELECT COUNT(DISTINCT OrderID) AS orders_covered, COUNT(DISTINCT ProductID) AS products_sold    -- 830, 77
FROM `order details`;

-- ---------------------------------------------------------------------
-- 2. UnitPrice
-- ---------------------------------------------------------------------
SELECT MIN(UnitPrice) AS min_price, MAX(UnitPrice) AS max_price,                                -- 2.00 and 263.50
       ROUND(AVG(UnitPrice),2) AS avg_price, SUM(UnitPrice <= 0) AS zero_or_negative            -- 0
FROM `order details`;

-- Price at sale vs current product price: never higher (information, see price discussion)
SELECT SUM(d.UnitPrice > p.UnitPrice) AS sold_above_list,                                       -- 0
       SUM(d.UnitPrice = p.UnitPrice) AS sold_at_list,                                          -- 1497
       SUM(d.UnitPrice < p.UnitPrice) AS sold_below_list                                        -- 658
FROM `order details` d JOIN products p ON d.ProductID = p.ProductID;

-- ---------------------------------------------------------------------
-- 3. Quantity
-- ---------------------------------------------------------------------
SELECT MIN(Quantity) AS min_qty, MAX(Quantity) AS max_qty,                                      -- 1 and 130
       ROUND(AVG(Quantity),1) AS avg_qty, SUM(Quantity <= 0) AS zero_or_negative                -- 0
FROM `order details`;

-- Largest quantities: real bulk orders or typos?
SELECT d.OrderID, p.ProductName, d.Quantity, d.UnitPrice
FROM `order details` d JOIN products p ON d.ProductID = p.ProductID
ORDER BY d.Quantity DESC LIMIT 5;

-- Quantity spread (most lines are small)
SELECT CASE WHEN Quantity <= 10 THEN '1-10' WHEN Quantity <= 30 THEN '11-30'
            WHEN Quantity <= 60 THEN '31-60' ELSE '61+' END AS qty_band, COUNT(*) AS n
FROM `order details` GROUP BY qty_band ORDER BY MIN(Quantity);

-- ---------------------------------------------------------------------
-- 4. Discount (a decimal number: check the exact values)
-- ---------------------------------------------------------------------
SELECT MIN(Discount) AS min_disc, MAX(Discount) AS max_disc,                                    -- 0 and 0.25
       SUM(Discount < 0 OR Discount > 1) AS out_of_range                                        -- 0
FROM `order details`;

SELECT ROUND(Discount, 2) AS discount, COUNT(*) AS n
FROM `order details` GROUP BY ROUND(Discount, 2) ORDER BY 1;                                    -- 0, .05, .10, .15, .20, .25, plus 8 odd lines at 1-6% (order 11077)

-- A FLOAT column would store 0.05 as 0.0500000007..., so compare distinct raw values with rounded ones
SELECT COUNT(DISTINCT Discount) AS distinct_raw, COUNT(DISTINCT ROUND(Discount,2)) AS distinct_rounded
FROM `order details`;

-- ---------------------------------------------------------------------
-- 5. REVENUE: control total and odd lines
-- ---------------------------------------------------------------------
SELECT ROUND(SUM(UnitPrice * Quantity * (1 - Discount)), 2) AS total_revenue,                   -- 1265793.04
       ROUND(MIN(UnitPrice * Quantity * (1 - Discount)), 2) AS smallest_line,
       ROUND(MAX(UnitPrice * Quantity * (1 - Discount)), 2) AS largest_line,
       SUM(UnitPrice * Quantity * (1 - Discount) <= 0) AS zero_or_negative_lines                -- 0
FROM `order details`;

-- Top 5 lines by revenue
SELECT d.OrderID, p.ProductName, d.Quantity, d.UnitPrice, d.Discount,
       ROUND(d.UnitPrice * d.Quantity * (1 - d.Discount), 2) AS line_revenue
FROM `order details` d JOIN products p ON d.ProductID = p.ProductID
ORDER BY line_revenue DESC LIMIT 5;
