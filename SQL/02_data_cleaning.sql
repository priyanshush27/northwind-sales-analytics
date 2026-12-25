-- =====================================================================
-- NORTHWIND TRADERS: TABLE-WISE DATA CLEANING (MySQL 8.0+)
-- Raw tables stay untouched. Each cleaned table is created as clean_<name>.
-- Use the clean_ tables for every EDA query and in Power BI.
-- BEFORE RUNNING: import the 8 dump files into a database named `northwind`.
-- Note: the raw order lines table is named `order details` (with a space).
-- =====================================================================

USE northwind;

-- Needed so the UPDATE statements below are allowed in MySQL Workbench
SET SQL_SAFE_UPDATES = 0;

-- Reusable rule for text columns:
--   TRIM(REGEXP_REPLACE(col, '\\s+', ' '))
-- removes leading/trailing spaces, line breaks, and double spaces.

-- ---------------------------------------------------------------------
-- 1. CATEGORIES  (drop Picture)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS clean_categories;
CREATE TABLE clean_categories AS
SELECT CategoryID,
       TRIM(CategoryName) AS CategoryName,
       TRIM(Description)  AS Description
FROM categories;

-- ---------------------------------------------------------------------
-- 2. SHIPPERS
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS clean_shippers;
CREATE TABLE clean_shippers AS
SELECT ShipperID,
       TRIM(CompanyName) AS CompanyName,
       TRIM(Phone)       AS Phone
FROM shippers;

-- ---------------------------------------------------------------------
-- 3. SUPPLIERS  (trim text, blank Region -> N/A, drop Fax and HomePage)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS clean_suppliers;
CREATE TABLE clean_suppliers AS
SELECT SupplierID,
       TRIM(REGEXP_REPLACE(CompanyName, '\\s+', ' '))  AS CompanyName,
       TRIM(REGEXP_REPLACE(ContactName, '\\s+', ' '))  AS ContactName,
       TRIM(ContactTitle)                              AS ContactTitle,
       TRIM(REGEXP_REPLACE(Address, '\\s+', ' '))      AS Address,
       TRIM(City)                                      AS City,
       COALESCE(NULLIF(TRIM(Region), ''), 'N/A')       AS Region,
       TRIM(PostalCode)                                AS PostalCode,   -- keep as text
       TRIM(Country)                                   AS Country,      -- fixes 'Sweden '
       TRIM(Phone)                                     AS Phone
FROM suppliers;

-- ---------------------------------------------------------------------
-- 4. CUSTOMERS  (trim text, remove line breaks, Region -> N/A,
--                drop Fax, Image, ImageThumbnail)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS clean_customers;
CREATE TABLE clean_customers AS
SELECT CustomerID,
       TRIM(REGEXP_REPLACE(CompanyName, '\\s+', ' '))  AS CompanyName,
       TRIM(REGEXP_REPLACE(ContactName, '\\s+', ' '))  AS ContactName,
       TRIM(ContactTitle)                              AS ContactTitle,
       TRIM(REGEXP_REPLACE(Address, '\\s+', ' '))      AS Address,
       TRIM(REGEXP_REPLACE(City, '\\s+', ' '))         AS City,         -- fixes 'Frankfurt a.M. '
       COALESCE(NULLIF(TRIM(Region), ''), 'N/A')       AS Region,
       TRIM(PostalCode)                                AS PostalCode,   -- keep as text
       TRIM(Country)                                   AS Country,
       TRIM(Phone)                                     AS Phone
FROM customers;

-- ---------------------------------------------------------------------
-- 5. EMPLOYEES  (dates to DATE, full name, manager name, tenure,
--                drop Photo and Notes; ReportsTo stays NULL for the top manager)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS clean_employees;
CREATE TABLE clean_employees AS
SELECT e.EmployeeID,
       TRIM(e.FirstName)                                   AS FirstName,
       TRIM(e.LastName)                                    AS LastName,
       CONCAT(TRIM(e.FirstName), ' ', TRIM(e.LastName))    AS FullName,
       TRIM(e.Title)                                       AS Title,
       TRIM(e.TitleOfCourtesy)                             AS TitleOfCourtesy,
       CAST(e.BirthDate AS DATE)                           AS BirthDate,
       CAST(e.HireDate  AS DATE)                           AS HireDate,
       TRIM(REGEXP_REPLACE(e.Address, '\\s+', ' '))        AS Address,
       TRIM(e.City)                                        AS City,
       COALESCE(NULLIF(TRIM(e.Region), ''), 'N/A')         AS Region,
       TRIM(e.PostalCode)                                  AS PostalCode,
       TRIM(e.Country)                                     AS Country,
       e.ReportsTo,
       -- tenure measured at the last order date in the data
       TIMESTAMPDIFF(YEAR, CAST(e.HireDate AS DATE),
                     (SELECT MAX(CAST(OrderDate AS DATE)) FROM orders)) AS TenureYears
FROM employees e;

-- Manager name added as a separate step (self-join)
ALTER TABLE clean_employees ADD COLUMN ManagerName VARCHAR(100);
UPDATE clean_employees e
LEFT JOIN clean_employees m ON e.ReportsTo = m.EmployeeID
SET e.ManagerName = COALESCE(m.FullName, 'No manager (top level)');

-- ---------------------------------------------------------------------
-- 6. PRODUCTS  (trim, labels, stock status)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS clean_products;
CREATE TABLE clean_products AS
SELECT ProductID,
       TRIM(ProductName)     AS ProductName,
       SupplierID,
       CategoryID,
       TRIM(QuantityPerUnit) AS QuantityPerUnit,
       UnitPrice,
       UnitsInStock,
       UnitsOnOrder,
       ReorderLevel,
       Discontinued,
       CASE WHEN Discontinued = 1 THEN 'Discontinued' ELSE 'Active' END AS ProductStatus,
       CASE WHEN UnitsInStock = 0                                 THEN 'Out of stock'
            WHEN ReorderLevel = 0                                 THEN 'No reorder rule'
            WHEN UnitsInStock <= ReorderLevel                     THEN 'At or below reorder level'
            ELSE 'OK' END                                         AS StockStatus
FROM products;

-- ---------------------------------------------------------------------
-- 7. ORDERS  (dates to DATE, trim, ShipRegion -> N/A, derived columns;
--             blank ShippedDate stays NULL = not shipped yet)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS clean_orders;
CREATE TABLE clean_orders AS
SELECT OrderID,
       CustomerID,
       EmployeeID,
       CAST(OrderDate    AS DATE)                           AS OrderDate,
       CAST(RequiredDate AS DATE)                           AS RequiredDate,
       CAST(ShippedDate  AS DATE)                           AS ShippedDate,
       ShipVia,
       Freight,
       TRIM(REGEXP_REPLACE(ShipName,    '\\s+', ' '))       AS ShipName,
       TRIM(REGEXP_REPLACE(ShipAddress, '\\s+', ' '))       AS ShipAddress,
       TRIM(REGEXP_REPLACE(ShipCity,    '\\s+', ' '))       AS ShipCity,
       COALESCE(NULLIF(TRIM(ShipRegion), ''), 'N/A')        AS ShipRegion,
       TRIM(ShipPostalCode)                                 AS ShipPostalCode,
       TRIM(ShipCountry)                                    AS ShipCountry
FROM orders;

-- Derived columns
ALTER TABLE clean_orders
  ADD COLUMN OrderYear      INT,
  ADD COLUMN OrderQuarter   INT,
  ADD COLUMN OrderMonth     INT,
  ADD COLUMN DaysToShip     INT,
  ADD COLUMN DeliveryStatus VARCHAR(20);

UPDATE clean_orders
SET OrderYear      = YEAR(OrderDate),
    OrderQuarter   = QUARTER(OrderDate),
    OrderMonth     = MONTH(OrderDate),
    DaysToShip     = DATEDIFF(ShippedDate, OrderDate),
    DeliveryStatus = CASE WHEN ShippedDate IS NULL           THEN 'Not shipped'
                          WHEN ShippedDate > RequiredDate    THEN 'Late'
                          ELSE 'On time' END;

-- ---------------------------------------------------------------------
-- 8. ORDER DETAILS  (revenue uses the price at time of sale)
-- ---------------------------------------------------------------------
DROP TABLE IF EXISTS clean_order_details;
CREATE TABLE clean_order_details AS
SELECT OrderID,
       ProductID,
       UnitPrice,
       Quantity,
       Discount,
       UnitPrice * Quantity * (1 - Discount) AS LineRevenue
FROM `order details`;

-- =====================================================================
-- VALIDATION: run these and compare with the expected values
-- =====================================================================

-- A. Row counts (raw vs clean must match)
SELECT 'customers'     AS tbl, (SELECT COUNT(*) FROM customers)     AS raw_rows, (SELECT COUNT(*) FROM clean_customers)     AS clean_rows
UNION ALL SELECT 'employees',     (SELECT COUNT(*) FROM employees),     (SELECT COUNT(*) FROM clean_employees)
UNION ALL SELECT 'orders',        (SELECT COUNT(*) FROM orders),        (SELECT COUNT(*) FROM clean_orders)
UNION ALL SELECT 'order_details', (SELECT COUNT(*) FROM `order details`), (SELECT COUNT(*) FROM clean_order_details)
UNION ALL SELECT 'products',      (SELECT COUNT(*) FROM products),      (SELECT COUNT(*) FROM clean_products)
UNION ALL SELECT 'suppliers',     (SELECT COUNT(*) FROM suppliers),     (SELECT COUNT(*) FROM clean_suppliers)
UNION ALL SELECT 'categories',    (SELECT COUNT(*) FROM categories),    (SELECT COUNT(*) FROM clean_categories)
UNION ALL SELECT 'shippers',      (SELECT COUNT(*) FROM shippers),      (SELECT COUNT(*) FROM clean_shippers);
-- Expected: customers 91, employees 9, orders 830, order_details 2155,
--           products 77, suppliers 29, categories 8, shippers 3

-- B. Control totals
SELECT ROUND(SUM(LineRevenue), 2) AS total_revenue FROM clean_order_details;           -- expected 1265793.04
SELECT COUNT(*) AS late_orders      FROM clean_orders WHERE DeliveryStatus = 'Late';        -- expected 37
SELECT COUNT(*) AS not_shipped      FROM clean_orders WHERE DeliveryStatus = 'Not shipped'; -- expected 21
SELECT COUNT(DISTINCT Country) AS supplier_countries FROM clean_suppliers;                 -- expected 16 (MySQL shows 16 even before cleaning; Excel and Power BI would show 17)

-- C. Orphan checks (every result must be 0)
SELECT COUNT(*) AS orphan_orders_customer FROM clean_orders o LEFT JOIN clean_customers c ON o.CustomerID = c.CustomerID WHERE c.CustomerID IS NULL;
SELECT COUNT(*) AS orphan_orders_employee FROM clean_orders o LEFT JOIN clean_employees e ON o.EmployeeID = e.EmployeeID WHERE e.EmployeeID IS NULL;
SELECT COUNT(*) AS orphan_lines_order     FROM clean_order_details d LEFT JOIN clean_orders o ON d.OrderID = o.OrderID WHERE o.OrderID IS NULL;
SELECT COUNT(*) AS orphan_lines_product   FROM clean_order_details d LEFT JOIN clean_products p ON d.ProductID = p.ProductID WHERE p.ProductID IS NULL;

-- D. Leftover whitespace (must be 0).
--    LENGTH is used because MySQL ignores trailing spaces when comparing with <> or GROUP BY.
SELECT COUNT(*) AS untrimmed FROM clean_suppliers WHERE LENGTH(Country) <> LENGTH(TRIM(Country));
SELECT COUNT(*) AS untrimmed FROM clean_orders    WHERE LENGTH(ShipCity) <> LENGTH(TRIM(ShipCity));
