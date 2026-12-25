-- =====================================================================
-- NORTHWIND TRADERS: VIEWS USED BY THE ANALYSIS (MySQL 8.0+)
-- Run after 02_data_cleaning.sql and before the analysis files.
-- =====================================================================
USE northwind;

-- One row per order line, with customer, product and category details
CREATE OR REPLACE VIEW v_sales AS
SELECT o.OrderID, o.OrderDate, o.OrderYear, o.OrderMonth, o.EmployeeID,
       cu.CustomerID, cu.CompanyName, cu.City, cu.Country,
       p.ProductID, p.ProductName, c.CategoryName,
       d.UnitPrice, d.Quantity, d.Discount, d.LineRevenue
FROM clean_order_details d
JOIN clean_orders     o  ON o.OrderID     = d.OrderID
JOIN clean_customers  cu ON cu.CustomerID = o.CustomerID
JOIN clean_products   p  ON p.ProductID   = d.ProductID
JOIN clean_categories c  ON c.CategoryID  = p.CategoryID;

-- One row per order, with its total value and number of lines
CREATE OR REPLACE VIEW v_orders AS
SELECT o.OrderID, o.CustomerID, o.EmployeeID,
       o.OrderDate, o.OrderYear, o.OrderMonth, o.Freight,
       COUNT(*)           AS line_count,
       SUM(d.LineRevenue) AS order_value
FROM clean_orders o
JOIN clean_order_details d ON d.OrderID = o.OrderID
GROUP BY o.OrderID, o.CustomerID, o.EmployeeID,
         o.OrderDate, o.OrderYear, o.OrderMonth, o.Freight;

-- Check: both views must give the same total revenue
SELECT (SELECT ROUND(SUM(LineRevenue), 2) FROM v_sales)  AS sales_total,    -- 1265793.04
       (SELECT ROUND(SUM(order_value), 2) FROM v_orders) AS orders_total,   -- 1265793.04
       (SELECT COUNT(*) FROM v_sales)                    AS order_lines,    -- 2155
       (SELECT COUNT(*) FROM v_orders)                   AS orders;         -- 830
