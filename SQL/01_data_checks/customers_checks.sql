-- =====================================================================
-- NORTHWIND: DATA-QUALITY CHECKS FOR THE `customers` TABLE (MySQL 8.0)
-- Read-only. Expected results are in the comments.
-- =====================================================================
USE northwind;

-- ---------------------------------------------------------------------
-- 1. ID COLUMN: CustomerID
-- ---------------------------------------------------------------------
SELECT COUNT(*) - COUNT(DISTINCT CustomerID) AS duplicate_ids FROM customers;          -- 0
SELECT COUNT(*) AS bad_pattern FROM customers
WHERE NOT REGEXP_LIKE(CustomerID, '^[A-Z]{5}$', 'c');                                  -- 0 (5 capital letters)

-- Customers who never placed an order (information, not an error)
SELECT c.CustomerID, c.CompanyName
FROM customers c LEFT JOIN orders o ON c.CustomerID = o.CustomerID
WHERE o.OrderID IS NULL;                                                               -- FISSA, PARIS

-- ---------------------------------------------------------------------
-- 2. TEXT BATTERY ON EVERY TEXT COLUMN (one tidy table)
--    edge_space / line_break / dbl_space / special / garbled  (same meaning as in orders)
-- ---------------------------------------------------------------------
SELECT 'CustomerID' AS col, COUNT(CustomerID) AS non_null,
       SUM(LENGTH(CustomerID) <> LENGTH(TRIM(CustomerID))) AS edge_space,
       SUM(CustomerID REGEXP '[[:cntrl:]]') AS line_break,
       SUM(CustomerID LIKE '%  %') AS dbl_space,
       SUM(CustomerID REGEXP '[^[:alnum:] .,&''/()-]' AND NOT CustomerID REGEXP '[[:cntrl:]]') AS special,
       SUM(BINARY CustomerID LIKE '%Ã%') AS garbled
FROM customers
UNION ALL
SELECT 'CompanyName', COUNT(CompanyName),
       SUM(LENGTH(CompanyName) <> LENGTH(TRIM(CompanyName))),
       SUM(CompanyName REGEXP '[[:cntrl:]]'),
       SUM(CompanyName LIKE '%  %'),
       SUM(CompanyName REGEXP '[^[:alnum:] .,&''/()-]' AND NOT CompanyName REGEXP '[[:cntrl:]]'),
       SUM(BINARY CompanyName LIKE '%Ã%')
FROM customers
UNION ALL
SELECT 'ContactName', COUNT(ContactName),
       SUM(LENGTH(ContactName) <> LENGTH(TRIM(ContactName))),
       SUM(ContactName REGEXP '[[:cntrl:]]'),
       SUM(ContactName LIKE '%  %'),
       SUM(ContactName REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ContactName REGEXP '[[:cntrl:]]'),
       SUM(BINARY ContactName LIKE '%Ã%')
FROM customers
UNION ALL
SELECT 'ContactTitle', COUNT(ContactTitle),
       SUM(LENGTH(ContactTitle) <> LENGTH(TRIM(ContactTitle))),
       SUM(ContactTitle REGEXP '[[:cntrl:]]'),
       SUM(ContactTitle LIKE '%  %'),
       SUM(ContactTitle REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ContactTitle REGEXP '[[:cntrl:]]'),
       SUM(BINARY ContactTitle LIKE '%Ã%')
FROM customers
UNION ALL
SELECT 'Address', COUNT(Address),
       SUM(LENGTH(Address) <> LENGTH(TRIM(Address))),
       SUM(Address REGEXP '[[:cntrl:]]'),
       SUM(Address LIKE '%  %'),
       SUM(Address REGEXP '[^[:alnum:] .,&''/()-]' AND NOT Address REGEXP '[[:cntrl:]]'),
       SUM(BINARY Address LIKE '%Ã%')
FROM customers
UNION ALL
SELECT 'City', COUNT(City),
       SUM(LENGTH(City) <> LENGTH(TRIM(City))),
       SUM(City REGEXP '[[:cntrl:]]'),
       SUM(City LIKE '%  %'),
       SUM(City REGEXP '[^[:alnum:] .,&''/()-]' AND NOT City REGEXP '[[:cntrl:]]'),
       SUM(BINARY City LIKE '%Ã%')
FROM customers
UNION ALL
SELECT 'Region', COUNT(Region),
       SUM(LENGTH(Region) <> LENGTH(TRIM(Region))),
       SUM(Region REGEXP '[[:cntrl:]]'),
       SUM(Region LIKE '%  %'),
       SUM(Region REGEXP '[^[:alnum:] .,&''/()-]' AND NOT Region REGEXP '[[:cntrl:]]'),
       SUM(BINARY Region LIKE '%Ã%')
FROM customers
UNION ALL
SELECT 'PostalCode', COUNT(PostalCode),
       SUM(LENGTH(PostalCode) <> LENGTH(TRIM(PostalCode))),
       SUM(PostalCode REGEXP '[[:cntrl:]]'),
       SUM(PostalCode LIKE '%  %'),
       SUM(PostalCode REGEXP '[^[:alnum:] .,&''/()-]' AND NOT PostalCode REGEXP '[[:cntrl:]]'),
       SUM(BINARY PostalCode LIKE '%Ã%')
FROM customers
UNION ALL
SELECT 'Country', COUNT(Country),
       SUM(LENGTH(Country) <> LENGTH(TRIM(Country))),
       SUM(Country REGEXP '[[:cntrl:]]'),
       SUM(Country LIKE '%  %'),
       SUM(Country REGEXP '[^[:alnum:] .,&''/()-]' AND NOT Country REGEXP '[[:cntrl:]]'),
       SUM(BINARY Country LIKE '%Ã%')
FROM customers
UNION ALL
SELECT 'Phone', COUNT(Phone),
       SUM(LENGTH(Phone) <> LENGTH(TRIM(Phone))),
       SUM(Phone REGEXP '[[:cntrl:]]'),
       SUM(Phone LIKE '%  %'),
       SUM(Phone REGEXP '[^0-9 .()+-]' AND NOT Phone REGEXP '[[:cntrl:]]'),      -- phones: only digits and . ( ) + - space are normal
       SUM(BINARY Phone LIKE '%Ã%')
FROM customers
UNION ALL
SELECT 'Fax', COUNT(Fax),
       SUM(LENGTH(Fax) <> LENGTH(TRIM(Fax))),
       SUM(Fax REGEXP '[[:cntrl:]]'),
       SUM(Fax LIKE '%  %'),
       SUM(Fax REGEXP '[^0-9 .()+-]' AND NOT Fax REGEXP '[[:cntrl:]]'),
       SUM(BINARY Fax LIKE '%Ã%')
FROM customers;

-- ---------------------------------------------------------------------
-- 3. CATEGORY COLUMNS: read the lists for spelling or case variants
-- ---------------------------------------------------------------------
SELECT Country, COUNT(*) AS n FROM customers GROUP BY Country ORDER BY Country;        -- 21 countries
SELECT Region,  COUNT(*) AS n FROM customers GROUP BY Region  ORDER BY n DESC;         -- NULL 60
SELECT ContactTitle, COUNT(*) AS n FROM customers GROUP BY ContactTitle ORDER BY n DESC;
SELECT City, COUNT(DISTINCT Country) AS countries                                      -- same city name in 2+ countries?
FROM customers GROUP BY City HAVING countries > 1;

-- ---------------------------------------------------------------------
-- 4. FORMAT CHECKS
-- ---------------------------------------------------------------------
-- The one missing postal code: which customer?
SELECT CustomerID, CompanyName, Country FROM customers WHERE PostalCode IS NULL;
-- Postal code format, per country (expect 0 each)
SELECT COUNT(*) AS usa_bad     FROM customers WHERE Country='USA'     AND PostalCode NOT REGEXP '^[0-9]{5}$';
SELECT COUNT(*) AS germany_bad FROM customers WHERE Country='Germany' AND PostalCode NOT REGEXP '^[0-9]{5}$';
SELECT COUNT(*) AS france_bad  FROM customers WHERE Country='France'  AND PostalCode NOT REGEXP '^[0-9]{5}$';
SELECT COUNT(*) AS uk_bad      FROM customers WHERE Country='UK'      AND PostalCode NOT REGEXP '^[A-Z]{1,2}[0-9][A-Z0-9]? ?[0-9][A-Z]{2}$';
SELECT COUNT(*) AS canada_bad  FROM customers WHERE Country='Canada'  AND PostalCode NOT REGEXP '^[A-Z][0-9][A-Z] ?[0-9][A-Z][0-9]$';

-- ---------------------------------------------------------------------
-- 5. EYEBALL THE PROBLEM ROWS (make the invisible visible)
-- ---------------------------------------------------------------------
SELECT CustomerID, CONCAT('[', City, ']') AS city_with_brackets
FROM customers WHERE LENGTH(City) <> LENGTH(TRIM(City));

SELECT CustomerID, HEX(Address) AS hex_value
FROM customers WHERE Address REGEXP '[[:cntrl:]]' LIMIT 5;

SELECT DISTINCT Address FROM customers
WHERE Address REGEXP '[^[:alnum:] .,&''/()-]' AND NOT Address REGEXP '[[:cntrl:]]' LIMIT 20;
