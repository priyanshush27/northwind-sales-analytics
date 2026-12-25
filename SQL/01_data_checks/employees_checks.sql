-- =====================================================================
-- NORTHWIND: DATA-QUALITY CHECKS FOR THE `employees` TABLE (MySQL 8.0)
-- Read-only. Expected results are in the comments.
-- =====================================================================
USE northwind;

-- 0. TINY TABLE: read all 9 rows first (Photo and Notes left out)
SELECT EmployeeID, FirstName, LastName, Title, TitleOfCourtesy, BirthDate, HireDate,
       City, Region, Country, Extension, ReportsTo
FROM employees;

-- ---------------------------------------------------------------------
-- 1. ID COLUMNS: EmployeeID, ReportsTo
-- ---------------------------------------------------------------------
SELECT COUNT(*) - COUNT(DISTINCT EmployeeID) AS duplicate_ids FROM employees;          -- 0

-- ReportsTo must point to an existing employee (NULL is allowed: top manager)
SELECT COUNT(*) AS orphan_manager FROM employees e
LEFT JOIN employees m ON e.ReportsTo = m.EmployeeID
WHERE e.ReportsTo IS NOT NULL AND m.EmployeeID IS NULL;                                -- 0

-- Nobody reports to themselves
SELECT COUNT(*) AS self_reporting FROM employees WHERE ReportsTo = EmployeeID;         -- 0

-- Every employee in orders exists here, and who has no orders
SELECT COUNT(*) AS orders_with_unknown_employee FROM orders o
LEFT JOIN employees e ON o.EmployeeID = e.EmployeeID WHERE e.EmployeeID IS NULL;       -- 0
SELECT e.EmployeeID, e.FirstName, e.LastName FROM employees e
LEFT JOIN orders o ON e.EmployeeID = o.EmployeeID WHERE o.OrderID IS NULL;             -- none

-- ---------------------------------------------------------------------
-- 2. DATE COLUMNS: BirthDate, HireDate
-- ---------------------------------------------------------------------
SELECT MIN(BirthDate) AS min_birth, MAX(BirthDate) AS max_birth,
       MIN(HireDate)  AS min_hire,  MAX(HireDate)  AS max_hire FROM employees;

SELECT COUNT(*) AS rows_with_time_part FROM employees
WHERE TIME(BirthDate) <> '00:00:00' OR TIME(HireDate) <> '00:00:00';                   -- 0

SELECT COUNT(*) AS hired_before_birth FROM employees WHERE HireDate <= BirthDate;      -- 0

-- Age at hire should be a realistic working age (18+)
SELECT EmployeeID, FirstName, TIMESTAMPDIFF(YEAR, BirthDate, HireDate) AS age_at_hire
FROM employees ORDER BY age_at_hire;

-- Business rule: no employee should have an order dated before their hire date
SELECT COUNT(*) AS orders_before_hire FROM orders o
JOIN employees e ON o.EmployeeID = e.EmployeeID WHERE o.OrderDate < e.HireDate;        -- 3 (Anne Dodsworth, flagged)

-- ---------------------------------------------------------------------
-- 3. TEXT BATTERY ON EVERY TEXT COLUMN
-- ---------------------------------------------------------------------
SELECT 'LastName' AS col, COUNT(LastName) AS non_null,
       SUM(LENGTH(LastName) <> LENGTH(TRIM(LastName))) AS edge_space,
       SUM(LastName REGEXP '[[:cntrl:]]') AS line_break,
       SUM(LastName LIKE '%  %') AS dbl_space,
       SUM(LastName REGEXP '[^[:alnum:] .,&''/()-]' AND NOT LastName REGEXP '[[:cntrl:]]') AS special,
       SUM(BINARY LastName LIKE '%Ã%') AS garbled
FROM employees
UNION ALL
SELECT 'FirstName', COUNT(FirstName),
       SUM(LENGTH(FirstName) <> LENGTH(TRIM(FirstName))), SUM(FirstName REGEXP '[[:cntrl:]]'), SUM(FirstName LIKE '%  %'),
       SUM(FirstName REGEXP '[^[:alnum:] .,&''/()-]' AND NOT FirstName REGEXP '[[:cntrl:]]'), SUM(BINARY FirstName LIKE '%Ã%')
FROM employees
UNION ALL
SELECT 'Title', COUNT(Title),
       SUM(LENGTH(Title) <> LENGTH(TRIM(Title))), SUM(Title REGEXP '[[:cntrl:]]'), SUM(Title LIKE '%  %'),
       SUM(Title REGEXP '[^[:alnum:] .,&''/()-]' AND NOT Title REGEXP '[[:cntrl:]]'), SUM(BINARY Title LIKE '%Ã%')
FROM employees
UNION ALL
SELECT 'TitleOfCourtesy', COUNT(TitleOfCourtesy),
       SUM(LENGTH(TitleOfCourtesy) <> LENGTH(TRIM(TitleOfCourtesy))), SUM(TitleOfCourtesy REGEXP '[[:cntrl:]]'), SUM(TitleOfCourtesy LIKE '%  %'),
       SUM(TitleOfCourtesy REGEXP '[^[:alnum:] .,&''/()-]' AND NOT TitleOfCourtesy REGEXP '[[:cntrl:]]'), SUM(BINARY TitleOfCourtesy LIKE '%Ã%')
FROM employees
UNION ALL
SELECT 'Address', COUNT(Address),
       SUM(LENGTH(Address) <> LENGTH(TRIM(Address))), SUM(Address REGEXP '[[:cntrl:]]'), SUM(Address LIKE '%  %'),
       SUM(Address REGEXP '[^[:alnum:] .,&''/()-]' AND NOT Address REGEXP '[[:cntrl:]]'), SUM(BINARY Address LIKE '%Ã%')
FROM employees
UNION ALL
SELECT 'City', COUNT(City),
       SUM(LENGTH(City) <> LENGTH(TRIM(City))), SUM(City REGEXP '[[:cntrl:]]'), SUM(City LIKE '%  %'),
       SUM(City REGEXP '[^[:alnum:] .,&''/()-]' AND NOT City REGEXP '[[:cntrl:]]'), SUM(BINARY City LIKE '%Ã%')
FROM employees
UNION ALL
SELECT 'Region', COUNT(Region),
       SUM(LENGTH(Region) <> LENGTH(TRIM(Region))), SUM(Region REGEXP '[[:cntrl:]]'), SUM(Region LIKE '%  %'),
       SUM(Region REGEXP '[^[:alnum:] .,&''/()-]' AND NOT Region REGEXP '[[:cntrl:]]'), SUM(BINARY Region LIKE '%Ã%')
FROM employees
UNION ALL
SELECT 'PostalCode', COUNT(PostalCode),
       SUM(LENGTH(PostalCode) <> LENGTH(TRIM(PostalCode))), SUM(PostalCode REGEXP '[[:cntrl:]]'), SUM(PostalCode LIKE '%  %'),
       SUM(PostalCode REGEXP '[^[:alnum:] .,&''/()-]' AND NOT PostalCode REGEXP '[[:cntrl:]]'), SUM(BINARY PostalCode LIKE '%Ã%')
FROM employees
UNION ALL
SELECT 'Country', COUNT(Country),
       SUM(LENGTH(Country) <> LENGTH(TRIM(Country))), SUM(Country REGEXP '[[:cntrl:]]'), SUM(Country LIKE '%  %'),
       SUM(Country REGEXP '[^[:alnum:] .,&''/()-]' AND NOT Country REGEXP '[[:cntrl:]]'), SUM(BINARY Country LIKE '%Ã%')
FROM employees
UNION ALL
SELECT 'HomePhone', COUNT(HomePhone),
       SUM(LENGTH(HomePhone) <> LENGTH(TRIM(HomePhone))), SUM(HomePhone REGEXP '[[:cntrl:]]'), SUM(HomePhone LIKE '%  %'),
       SUM(HomePhone REGEXP '[^0-9 .()+-]' AND NOT HomePhone REGEXP '[[:cntrl:]]'), SUM(BINARY HomePhone LIKE '%Ã%')
FROM employees
UNION ALL
SELECT 'Extension', COUNT(Extension),
       SUM(LENGTH(Extension) <> LENGTH(TRIM(Extension))), SUM(Extension REGEXP '[[:cntrl:]]'), SUM(Extension LIKE '%  %'),
       SUM(Extension REGEXP '[^0-9]' AND NOT Extension REGEXP '[[:cntrl:]]'), SUM(BINARY Extension LIKE '%Ã%')
FROM employees;

-- ---------------------------------------------------------------------
-- 4. CATEGORY COLUMNS: read the lists
-- ---------------------------------------------------------------------
SELECT Title, COUNT(*) AS n FROM employees GROUP BY Title ORDER BY n DESC;
SELECT TitleOfCourtesy, COUNT(*) AS n FROM employees GROUP BY TitleOfCourtesy;
SELECT Country, City, COUNT(*) AS n FROM employees GROUP BY Country, City;
SELECT Region, COUNT(*) AS n FROM employees GROUP BY Region;                           -- NULL 4

-- ---------------------------------------------------------------------
-- 5. FORMAT CHECKS
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS extension_bad FROM employees WHERE Extension NOT REGEXP '^[0-9]{3,4}$';  -- 0
SELECT COUNT(*) AS uk_postal_bad FROM employees
WHERE Country='UK' AND PostalCode NOT REGEXP '^[A-Z]{1,2}[0-9][A-Z0-9]? ?[0-9][A-Z]{2}$';    -- 0
SELECT COUNT(*) AS usa_postal_bad FROM employees
WHERE Country='USA' AND PostalCode NOT REGEXP '^[0-9]{5}$';                                  -- 0

-- ---------------------------------------------------------------------
-- 6. EYEBALL
-- ---------------------------------------------------------------------
SELECT EmployeeID, HEX(Address) AS hex_address FROM employees WHERE Address REGEXP '[[:cntrl:]]';
SELECT EmployeeID, CONCAT('[', Title, ']') AS title_brackets FROM employees WHERE LENGTH(Title) <> LENGTH(TRIM(Title));
