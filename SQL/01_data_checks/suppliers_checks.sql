-- =====================================================================
-- NORTHWIND: DATA-QUALITY CHECKS FOR THE `suppliers` TABLE (MySQL 8.0)
-- Read-only. HomePage is left out (24 of 29 missing, decided to drop).
-- Expected results are in the comments.
-- =====================================================================
USE northwind;

-- ---------------------------------------------------------------------
-- 1. ID COLUMN: SupplierID
-- ---------------------------------------------------------------------
SELECT COUNT(*) - COUNT(DISTINCT SupplierID)  AS duplicate_ids   FROM suppliers;       -- 0
SELECT COUNT(*) - COUNT(DISTINCT CompanyName) AS duplicate_names FROM suppliers;       -- 0

-- Every product's supplier exists (expect 0), and suppliers with no products
SELECT COUNT(*) AS products_with_unknown_supplier FROM products p
LEFT JOIN suppliers s ON p.SupplierID = s.SupplierID WHERE s.SupplierID IS NULL;       -- 0
SELECT s.SupplierID, s.CompanyName FROM suppliers s
LEFT JOIN products p ON s.SupplierID = p.SupplierID WHERE p.ProductID IS NULL;         -- none

-- ---------------------------------------------------------------------
-- 2. TEXT BATTERY ON EVERY TEXT COLUMN
-- ---------------------------------------------------------------------
SELECT 'CompanyName' AS col, COUNT(CompanyName) AS non_null,
       SUM(LENGTH(CompanyName) <> LENGTH(TRIM(CompanyName))) AS edge_space,
       SUM(CompanyName REGEXP '[[:cntrl:]]') AS line_break,
       SUM(CompanyName LIKE '%  %') AS dbl_space,
       SUM(CompanyName REGEXP '[^[:alnum:] .,&''/()-]' AND NOT CompanyName REGEXP '[[:cntrl:]]') AS special,
       SUM(BINARY CompanyName LIKE '%Ã%') AS garbled
FROM suppliers
UNION ALL
SELECT 'ContactName', COUNT(ContactName),
       SUM(LENGTH(ContactName) <> LENGTH(TRIM(ContactName))), SUM(ContactName REGEXP '[[:cntrl:]]'), SUM(ContactName LIKE '%  %'),
       SUM(ContactName REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ContactName REGEXP '[[:cntrl:]]'), SUM(BINARY ContactName LIKE '%Ã%')
FROM suppliers
UNION ALL
SELECT 'ContactTitle', COUNT(ContactTitle),
       SUM(LENGTH(ContactTitle) <> LENGTH(TRIM(ContactTitle))), SUM(ContactTitle REGEXP '[[:cntrl:]]'), SUM(ContactTitle LIKE '%  %'),
       SUM(ContactTitle REGEXP '[^[:alnum:] .,&''/()-]' AND NOT ContactTitle REGEXP '[[:cntrl:]]'), SUM(BINARY ContactTitle LIKE '%Ã%')
FROM suppliers
UNION ALL
SELECT 'Address', COUNT(Address),
       SUM(LENGTH(Address) <> LENGTH(TRIM(Address))), SUM(Address REGEXP '[[:cntrl:]]'), SUM(Address LIKE '%  %'),
       SUM(Address REGEXP '[^[:alnum:] .,&''/()-]' AND NOT Address REGEXP '[[:cntrl:]]'), SUM(BINARY Address LIKE '%Ã%')
FROM suppliers
UNION ALL
SELECT 'City', COUNT(City),
       SUM(LENGTH(City) <> LENGTH(TRIM(City))), SUM(City REGEXP '[[:cntrl:]]'), SUM(City LIKE '%  %'),
       SUM(City REGEXP '[^[:alnum:] .,&''/()-]' AND NOT City REGEXP '[[:cntrl:]]'), SUM(BINARY City LIKE '%Ã%')
FROM suppliers
UNION ALL
SELECT 'Region', COUNT(Region),
       SUM(LENGTH(Region) <> LENGTH(TRIM(Region))), SUM(Region REGEXP '[[:cntrl:]]'), SUM(Region LIKE '%  %'),
       SUM(Region REGEXP '[^[:alnum:] .,&''/()-]' AND NOT Region REGEXP '[[:cntrl:]]'), SUM(BINARY Region LIKE '%Ã%')
FROM suppliers
UNION ALL
SELECT 'PostalCode', COUNT(PostalCode),
       SUM(LENGTH(PostalCode) <> LENGTH(TRIM(PostalCode))), SUM(PostalCode REGEXP '[[:cntrl:]]'), SUM(PostalCode LIKE '%  %'),
       SUM(PostalCode REGEXP '[^[:alnum:] .,&''/()-]' AND NOT PostalCode REGEXP '[[:cntrl:]]'), SUM(BINARY PostalCode LIKE '%Ã%')
FROM suppliers
UNION ALL
SELECT 'Country', COUNT(Country),
       SUM(LENGTH(Country) <> LENGTH(TRIM(Country))), SUM(Country REGEXP '[[:cntrl:]]'), SUM(Country LIKE '%  %'),
       SUM(Country REGEXP '[^[:alnum:] .,&''/()-]' AND NOT Country REGEXP '[[:cntrl:]]'), SUM(BINARY Country LIKE '%Ã%')
FROM suppliers
UNION ALL
SELECT 'Phone', COUNT(Phone),
       SUM(LENGTH(Phone) <> LENGTH(TRIM(Phone))), SUM(Phone REGEXP '[[:cntrl:]]'), SUM(Phone LIKE '%  %'),
       SUM(Phone REGEXP '[^0-9 .()+-]' AND NOT Phone REGEXP '[[:cntrl:]]'), SUM(BINARY Phone LIKE '%Ã%')
FROM suppliers
UNION ALL
SELECT 'Fax', COUNT(Fax),
       SUM(LENGTH(Fax) <> LENGTH(TRIM(Fax))), SUM(Fax REGEXP '[[:cntrl:]]'), SUM(Fax LIKE '%  %'),
       SUM(Fax REGEXP '[^0-9 .()+-]' AND NOT Fax REGEXP '[[:cntrl:]]'), SUM(BINARY Fax LIKE '%Ã%')
FROM suppliers;

-- ---------------------------------------------------------------------
-- 3. CATEGORY COLUMNS
-- ---------------------------------------------------------------------
-- The trailing-space trap: the first count hides 'Sweden ' inside 'Sweden', the second does not
SELECT COUNT(DISTINCT Country) AS countries_mysql_view,                                 -- 16
       COUNT(DISTINCT BINARY Country) AS countries_exact                                -- 17
FROM suppliers;

SELECT CONCAT('[', Country, ']') AS country_with_brackets, COUNT(*) AS n
FROM suppliers GROUP BY Country ORDER BY Country;
SELECT Region, COUNT(*) AS n FROM suppliers GROUP BY Region ORDER BY n DESC;           -- NULL 20
SELECT ContactTitle, COUNT(*) AS n FROM suppliers GROUP BY ContactTitle ORDER BY n DESC;
SELECT City, COUNT(DISTINCT Country) AS countries FROM suppliers GROUP BY City HAVING countries > 1;

-- ---------------------------------------------------------------------
-- 4. FORMAT CHECKS
-- ---------------------------------------------------------------------
SELECT COUNT(*) AS usa_postal_bad     FROM suppliers WHERE Country='USA'     AND PostalCode NOT REGEXP '^[0-9]{5}$';
SELECT COUNT(*) AS germany_postal_bad FROM suppliers WHERE Country='Germany' AND PostalCode NOT REGEXP '^[0-9]{5}$';
SELECT COUNT(*) AS france_postal_bad  FROM suppliers WHERE Country='France'  AND PostalCode NOT REGEXP '^[0-9]{5}$';
SELECT COUNT(*) AS uk_postal_bad      FROM suppliers WHERE Country='UK'
  AND PostalCode NOT REGEXP '^[A-Z]{1,2}[0-9][A-Z0-9]? ?[0-9][A-Z]{2}$';               -- 1 ('M14 GSD', kept as is)

-- ---------------------------------------------------------------------
-- 5. EYEBALL
-- ---------------------------------------------------------------------
SELECT SupplierID, CONCAT('[', Country, ']') AS country_brackets
FROM suppliers WHERE LENGTH(Country) <> LENGTH(TRIM(Country));
SELECT SupplierID, HEX(Address) AS hex_address FROM suppliers WHERE Address REGEXP '[[:cntrl:]]' LIMIT 5;
SELECT DISTINCT Address FROM suppliers
WHERE Address REGEXP '[^[:alnum:] .,&''/()-]' AND NOT Address REGEXP '[[:cntrl:]]' LIMIT 20;
