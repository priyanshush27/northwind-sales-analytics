-- =====================================================================
-- NORTHWIND: DATA-QUALITY CHECKS FOR THE `orders` TABLE (MySQL 8.0)
-- Read-only. Nothing is changed. Run section by section.
-- Expected results (from the Northwind dump) are in the comments.
-- =====================================================================
USE northwind;

-- ---------------------------------------------------------------------
-- 0. PROFILE THE TABLE
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS total_rows FROM orders;                         -- 830
DESCRIBE orders;                                                   -- data types of all 14 columns
SELECT COUNT(*) - COUNT(DISTINCT OrderID) AS duplicate_orderids    -- 0
FROM orders;

-- ---------------------------------------------------------------------
-- 1. NULLS AND BLANKS, ALL 14 COLUMNS IN ONE QUERY
--    Text columns: NULL or empty/spaces-only. Other columns: NULL only.
-- ---------------------------------------------------------------------
SELECT
  SUM(OrderID      IS NULL)                         AS OrderID,        -- 0
  SUM(CustomerID   IS NULL OR TRIM(CustomerID)='')  AS CustomerID,     -- 0
  SUM(EmployeeID   IS NULL)                         AS EmployeeID,     -- 0
  SUM(OrderDate    IS NULL)                         AS OrderDate,      -- 0
  SUM(RequiredDate IS NULL)                         AS RequiredDate,   -- 0
  SUM(ShippedDate  IS NULL)                         AS ShippedDate,    -- 21  (not shipped yet)
  SUM(ShipVia      IS NULL)                         AS ShipVia,        -- 0
  SUM(Freight      IS NULL)                         AS Freight,        -- 0
  SUM(ShipName     IS NULL OR TRIM(ShipName)='')    AS ShipName,       -- 0
  SUM(ShipAddress  IS NULL OR TRIM(ShipAddress)='') AS ShipAddress,    -- 0
  SUM(ShipCity     IS NULL OR TRIM(ShipCity)='')    AS ShipCity,       -- 0
  SUM(ShipRegion   IS NULL OR TRIM(ShipRegion)='')  AS ShipRegion,     -- 507
  SUM(ShipPostalCode IS NULL OR TRIM(ShipPostalCode)='') AS ShipPostalCode, -- 19
  SUM(ShipCountry  IS NULL OR TRIM(ShipCountry)='') AS ShipCountry     -- 0
FROM orders;

-- ---------------------------------------------------------------------
-- 2. ID COLUMNS: OrderID, CustomerID, EmployeeID, ShipVia
-- ---------------------------------------------------------------------
-- 2a. CustomerID must be exactly 5 capital letters (case-sensitive check)
SELECT COUNT(*) AS bad_customerid_pattern                           -- 0
FROM orders
WHERE NOT REGEXP_LIKE(CustomerID, '^[A-Z]{5}$', 'c');

-- 2b. Orphan checks: every foreign key must exist in its parent table
SELECT COUNT(*) AS orphan_customer                                  -- 0
FROM orders o LEFT JOIN customers c ON o.CustomerID = c.CustomerID
WHERE c.CustomerID IS NULL;

SELECT COUNT(*) AS orphan_employee                                  -- 0
FROM orders o LEFT JOIN employees e ON o.EmployeeID = e.EmployeeID
WHERE e.EmployeeID IS NULL;

SELECT COUNT(*) AS orphan_shipper                                   -- 0
FROM orders o LEFT JOIN shippers s ON o.ShipVia = s.ShipperID
WHERE s.ShipperID IS NULL;

-- 2c. Read the distinct values of the small ID columns
SELECT ShipVia,    COUNT(*) AS n FROM orders GROUP BY ShipVia    ORDER BY ShipVia;     -- 1: 249, 2: 326, 3: 255
SELECT EmployeeID, COUNT(*) AS n FROM orders GROUP BY EmployeeID ORDER BY EmployeeID;  -- 9 employees

-- ---------------------------------------------------------------------
-- 3. DATE COLUMNS: OrderDate, RequiredDate, ShippedDate
-- ---------------------------------------------------------------------
-- 3a. Range (look for placeholder dates like 1900-01-01 or future dates)
SELECT MIN(OrderDate)    AS min_order,    MAX(OrderDate)    AS max_order,      -- 1994-08-04 to 1996-06-05
       MIN(RequiredDate) AS min_required, MAX(RequiredDate) AS max_required,
       MIN(ShippedDate)  AS min_shipped,  MAX(ShippedDate)  AS max_shipped
FROM orders;

-- 3b. Logical order of dates
SELECT COUNT(*) AS shipped_before_order  FROM orders WHERE ShippedDate  < OrderDate;   -- 0
SELECT COUNT(*) AS required_before_order FROM orders WHERE RequiredDate < OrderDate;   -- 0

-- 3c. Hidden time part (column is datetime, we want pure dates)
SELECT COUNT(*) AS rows_with_time_part                                                 -- 0
FROM orders
WHERE TIME(OrderDate)    <> '00:00:00'
   OR TIME(RequiredDate) <> '00:00:00'
   OR TIME(ShippedDate)  <> '00:00:00';

-- 3d. Business rule: how many orders are late / not shipped (info, not an error)
SELECT SUM(ShippedDate IS NULL)          AS not_shipped,                 -- 21
       SUM(ShippedDate > RequiredDate)   AS late                         -- 37
FROM orders;

-- ---------------------------------------------------------------------
-- 4. NUMERIC COLUMN: Freight
-- ---------------------------------------------------------------------
SELECT MIN(Freight) AS min_freight,                                      -- 0.02
       MAX(Freight) AS max_freight,                                      -- 1007.64 (real outlier, keep)
       ROUND(AVG(Freight), 2) AS avg_freight,
       SUM(Freight <= 0) AS zero_or_negative                             -- 0
FROM orders;

-- ---------------------------------------------------------------------
-- 5. TEXT BATTERY ON EVERY TEXT COLUMN (one tidy result table)
--    edge_space = leading/trailing spaces   (LENGTH, because = ignores trailing spaces)
--    line_break = control characters (CR, LF, tab)
--    dbl_space  = two spaces in a row
--    special    = characters outside letters/digits/space and . , & ' / ( ) -
--                 (a list to READ, not an automatic error)
--    garbled    = text decoded with the wrong encoding (BINARY avoids A = Ã)
-- ---------------------------------------------------------------------
SELECT 'CustomerID' AS col, COUNT(CustomerID) AS non_null,
       SUM(LENGTH(CustomerID) <> LENGTH(TRIM(CustomerID))) AS edge_space,
       SUM(CustomerID REGEXP '[[:cntrl:]]') AS line_break,
       SUM(CustomerID LIKE '%  %') AS dbl_space,
       SUM(CustomerID REGEXP '[^[:alnum:] .,&''/()-]' AND NOT CustomerID REGEXP '[[:cntrl:]]') AS special,
       SUM(BINARY CustomerID LIKE '%Ã%') AS garbled
FROM orders
UNION ALL
SELECT 'ShipName', COUNT(ShipName),
       SUM(LENGTH(ShipName) <> LENGTH(TRIM(ShipName))),
       SUM(ShipName REGEXP '[[:cntrl:]]'),
       SUM(ShipName LIKE '%  %'),
       SUM(ShipName REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ShipName REGEXP '[[:cntrl:]]'),
       SUM(BINARY ShipName LIKE '%Ã%')
FROM orders
UNION ALL
SELECT 'ShipAddress', COUNT(ShipAddress),
       SUM(LENGTH(ShipAddress) <> LENGTH(TRIM(ShipAddress))),
       SUM(ShipAddress REGEXP '[[:cntrl:]]'),
       SUM(ShipAddress LIKE '%  %'),
       SUM(ShipAddress REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ShipAddress REGEXP '[[:cntrl:]]'),
       SUM(BINARY ShipAddress LIKE '%Ã%')
FROM orders
UNION ALL
SELECT 'ShipCity', COUNT(ShipCity),
       SUM(LENGTH(ShipCity) <> LENGTH(TRIM(ShipCity))),
       SUM(ShipCity REGEXP '[[:cntrl:]]'),
       SUM(ShipCity LIKE '%  %'),
       SUM(ShipCity REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ShipCity REGEXP '[[:cntrl:]]'),
       SUM(BINARY ShipCity LIKE '%Ã%')
FROM orders
UNION ALL
SELECT 'ShipRegion', COUNT(ShipRegion),
       SUM(LENGTH(ShipRegion) <> LENGTH(TRIM(ShipRegion))),
       SUM(ShipRegion REGEXP '[[:cntrl:]]'),
       SUM(ShipRegion LIKE '%  %'),
       SUM(ShipRegion REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ShipRegion REGEXP '[[:cntrl:]]'),
       SUM(BINARY ShipRegion LIKE '%Ã%')
FROM orders
UNION ALL
SELECT 'ShipPostalCode', COUNT(ShipPostalCode),
       SUM(LENGTH(ShipPostalCode) <> LENGTH(TRIM(ShipPostalCode))),
       SUM(ShipPostalCode REGEXP '[[:cntrl:]]'),
       SUM(ShipPostalCode LIKE '%  %'),
       SUM(ShipPostalCode REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ShipPostalCode REGEXP '[[:cntrl:]]'),
       SUM(BINARY ShipPostalCode LIKE '%Ã%')
FROM orders
UNION ALL
SELECT 'ShipCountry', COUNT(ShipCountry),
       SUM(LENGTH(ShipCountry) <> LENGTH(TRIM(ShipCountry))),
       SUM(ShipCountry REGEXP '[[:cntrl:]]'),
       SUM(ShipCountry LIKE '%  %'),
       SUM(ShipCountry REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ShipCountry REGEXP '[[:cntrl:]]'),
       SUM(BINARY ShipCountry LIKE '%Ã%')
FROM orders;
-- Expected non-zero cells: ShipAddress edge 3, line_break 47, dbl_space 28, special 32 ('#', fine to keep)
--                          ShipCity edge_space 15. Everything else 0.

-- ---------------------------------------------------------------------
-- 6. CATEGORY COLUMNS: read the list for spelling / case variants
-- ---------------------------------------------------------------------
SELECT ShipCountry, COUNT(*) AS n FROM orders GROUP BY ShipCountry ORDER BY ShipCountry;   -- 21 countries
SELECT ShipRegion,  COUNT(*) AS n FROM orders GROUP BY ShipRegion  ORDER BY n DESC;        -- NULL 507; codes (SP, RJ...) and full names (Co. Cork...) mixed, keep
SELECT ShipCity,    COUNT(*) AS n FROM orders GROUP BY ShipCity    ORDER BY ShipCity;      -- scan for near-duplicates

-- ---------------------------------------------------------------------
-- 7. SHIPPOSTALCODE: format check per country (every result must be 0)
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS usa_bad     FROM orders WHERE ShipCountry='USA'     AND ShipPostalCode NOT REGEXP '^[0-9]{5}$';
SELECT COUNT(*) AS germany_bad FROM orders WHERE ShipCountry='Germany' AND ShipPostalCode NOT REGEXP '^[0-9]{5}$';
SELECT COUNT(*) AS france_bad  FROM orders WHERE ShipCountry='France'  AND ShipPostalCode NOT REGEXP '^[0-9]{5}$';
SELECT COUNT(*) AS uk_bad      FROM orders WHERE ShipCountry='UK'      AND ShipPostalCode NOT REGEXP '^[A-Z]{1,2}[0-9][A-Z0-9]? ?[0-9][A-Z]{2}$';
SELECT COUNT(*) AS canada_bad  FROM orders WHERE ShipCountry='Canada'  AND ShipPostalCode NOT REGEXP '^[A-Z][0-9][A-Z] ?[0-9][A-Z][0-9]$';
SELECT COUNT(*) AS brazil_bad  FROM orders WHERE ShipCountry='Brazil'  AND ShipPostalCode NOT REGEXP '^[0-9]{5}-[0-9]{3}$';

-- Which countries hold the NULL postal codes? (expect only Ireland, 19 rows)
SELECT ShipCountry, COUNT(*) AS null_postal FROM orders WHERE ShipPostalCode IS NULL GROUP BY ShipCountry;

-- ---------------------------------------------------------------------
-- 8. EYEBALL THE PROBLEM ROWS (decide fix / flag / keep)
-- ---------------------------------------------------------------------
SELECT OrderID, CONCAT('[', ShipCity, ']') AS city_with_brackets       -- brackets make trailing spaces visible
FROM orders WHERE LENGTH(ShipCity) <> LENGTH(TRIM(ShipCity)) LIMIT 10;

SELECT OrderID, HEX(ShipAddress) AS hex_value                          -- 0D0A = CR + LF line break
FROM orders WHERE ShipAddress REGEXP '[[:cntrl:]]' LIMIT 5;

SELECT DISTINCT ShipAddress                                            -- '#' addresses: legitimate, keep
FROM orders
WHERE ShipAddress REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ShipAddress REGEXP '[[:cntrl:]]'
LIMIT 20;
