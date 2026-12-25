-- =====================================================================
-- NORTHWIND: DATA-QUALITY CHECKS FOR THE `products` TABLE (MySQL 8.0)
-- Read-only. Expected results are in the comments.
-- =====================================================================
USE northwind;

-- ---------------------------------------------------------------------
-- 1. ID COLUMNS: ProductID, SupplierID, CategoryID
-- ---------------------------------------------------------------------
SELECT COUNT(*) - COUNT(DISTINCT ProductID)   AS duplicate_ids   FROM products;        -- 0
SELECT COUNT(*) - COUNT(DISTINCT ProductName) AS duplicate_names FROM products;        -- 0 (same name twice would be suspicious)

SELECT COUNT(*) AS orphan_supplier FROM products p
LEFT JOIN suppliers s ON p.SupplierID = s.SupplierID WHERE s.SupplierID IS NULL;       -- 0
SELECT COUNT(*) AS orphan_category FROM products p
LEFT JOIN categories c ON p.CategoryID = c.CategoryID WHERE c.CategoryID IS NULL;      -- 0

-- Every product in order details must exist here (expect 0)
SELECT COUNT(*) AS lines_with_unknown_product FROM `order details` d
LEFT JOIN products p ON d.ProductID = p.ProductID WHERE p.ProductID IS NULL;           -- 0

-- Products that were never ordered (information, not an error)
SELECT p.ProductID, p.ProductName FROM products p
LEFT JOIN `order details` d ON p.ProductID = d.ProductID WHERE d.OrderID IS NULL;      -- none

-- Small ID columns: read the distribution
SELECT CategoryID, COUNT(*) AS n FROM products GROUP BY CategoryID ORDER BY CategoryID;   -- 8 categories
SELECT COUNT(DISTINCT SupplierID) AS suppliers_used FROM products;                         -- 29

-- ---------------------------------------------------------------------
-- 2. NUMERIC COLUMNS: UnitPrice, UnitsInStock, UnitsOnOrder, ReorderLevel
-- ---------------------------------------------------------------------
SELECT MIN(UnitPrice) AS min_price, MAX(UnitPrice) AS max_price,
       ROUND(AVG(UnitPrice),2) AS avg_price,
       SUM(UnitPrice <= 0) AS price_zero_or_negative                                  -- 0
FROM products;

SELECT SUM(UnitsInStock < 0) AS stock_negative, SUM(UnitsOnOrder < 0) AS onorder_negative,
       SUM(ReorderLevel < 0) AS reorder_negative,                                      -- all 0
       MAX(UnitsInStock) AS max_stock, MAX(UnitsOnOrder) AS max_onorder, MAX(ReorderLevel) AS max_reorder
FROM products;

-- Zeros: valid or hidden missing data?
SELECT SUM(UnitsInStock = 0) AS stock_zero,        -- 5  (out of stock, valid)
       SUM(UnitsOnOrder = 0) AS onorder_zero,      -- nothing on order, valid
       SUM(ReorderLevel = 0) AS reorder_zero       -- 24 (no reorder rule, judge below)
FROM products;

-- Discontinued must be only 0 or 1
SELECT Discontinued, COUNT(*) AS n FROM products GROUP BY Discontinued;                -- 0: 69, 1: 8

-- ---------------------------------------------------------------------
-- 3. LOGIC CHECKS BETWEEN COLUMNS
-- ---------------------------------------------------------------------
-- Discontinued products should not have stock on order
SELECT ProductID, ProductName, UnitsInStock, UnitsOnOrder, Discontinued
FROM products WHERE Discontinued = 1 AND UnitsOnOrder > 0;                             -- none

-- Products already out of stock with nothing on order and still active
SELECT ProductID, ProductName, UnitsInStock, UnitsOnOrder, ReorderLevel
FROM products WHERE UnitsInStock = 0 AND UnitsOnOrder = 0 AND Discontinued = 0;       -- none

-- Are the zero reorder levels spread across categories or concentrated?
SELECT CategoryID, COUNT(*) AS n, SUM(ReorderLevel = 0) AS no_reorder_rule
FROM products GROUP BY CategoryID ORDER BY CategoryID;

-- ---------------------------------------------------------------------
-- 4. TEXT BATTERY: ProductName, QuantityPerUnit
-- ---------------------------------------------------------------------
SELECT 'ProductName' AS col, COUNT(ProductName) AS non_null,
       SUM(LENGTH(ProductName) <> LENGTH(TRIM(ProductName))) AS edge_space,
       SUM(ProductName REGEXP '[[:cntrl:]]') AS line_break,
       SUM(ProductName LIKE '%  %') AS dbl_space,
       SUM(ProductName REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ProductName REGEXP '[[:cntrl:]]') AS special,
       SUM(BINARY ProductName LIKE '%Ã%') AS garbled
FROM products
UNION ALL
SELECT 'QuantityPerUnit', COUNT(QuantityPerUnit),
       SUM(LENGTH(QuantityPerUnit) <> LENGTH(TRIM(QuantityPerUnit))),
       SUM(QuantityPerUnit REGEXP '[[:cntrl:]]'),
       SUM(QuantityPerUnit LIKE '%  %'),
       SUM(QuantityPerUnit REGEXP '[^[:alnum:] .,&''/()-]' AND NOT QuantityPerUnit REGEXP '[[:cntrl:]]'),
       SUM(BINARY QuantityPerUnit LIKE '%Ã%')
FROM products;

-- ---------------------------------------------------------------------
-- 5. EYEBALL
-- ---------------------------------------------------------------------
SELECT DISTINCT ProductName FROM products
WHERE ProductName REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ProductName REGEXP '[[:cntrl:]]';   -- accents, apostrophes
SELECT DISTINCT QuantityPerUnit FROM products
WHERE QuantityPerUnit REGEXP '[^[:alnum:] .,&''/()-]' AND NOT QuantityPerUnit REGEXP '[[:cntrl:]]';
SELECT QuantityPerUnit, COUNT(*) AS n FROM products GROUP BY QuantityPerUnit ORDER BY n DESC LIMIT 15;

-- ---------------------------------------------------------------------
-- 6. PRICE AT SALE vs CURRENT PRICE (information, not an error)
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS lines_total,
       SUM(d.UnitPrice <> p.UnitPrice) AS lines_with_different_price                   -- 658 of 2155
FROM `order details` d JOIN products p ON d.ProductID = p.ProductID;
