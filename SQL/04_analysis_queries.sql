-- =====================================================================
-- NORTHWIND TRADERS: THE 15 BUSINESS QUESTIONS (MySQL 8.0+)
-- Each query sits under its question and a short answer.
-- Run 02_data_cleaning.sql and 03_create_views.sql first.
-- =====================================================================
USE northwind;

-- ---------------------------------------------------------------------
-- Q1. What is the average number of orders per customer? Are there high-value repeat customers?
-- Answer: A customer places 9.33 orders on average. Yes, 27 customers are high-value repeat
--         customers, bringing 72.3% of revenue.
-- ---------------------------------------------------------------------
-- Customer table
WITH c AS (
  SELECT o.CustomerID, cu.CompanyName, cu.Country,
         COUNT(DISTINCT o.OrderID) AS orders,
         SUM(d.LineRevenue)        AS revenue
  FROM clean_orders o
  JOIN clean_order_details d  ON d.OrderID     = o.OrderID
  JOIN clean_customers     cu ON cu.CustomerID = o.CustomerID
  GROUP BY o.CustomerID, cu.CompanyName, cu.Country
)
SELECT CustomerID, CompanyName, Country, orders, revenue,
       ROUND(100 * revenue / SUM(revenue) OVER (), 2) AS pct_revenue,
       CASE WHEN orders  > (SELECT AVG(orders)  FROM c)
             AND revenue > (SELECT AVG(revenue) FROM c)
            THEN 'High-value repeat' ELSE 'Other' END AS customer_type
FROM c
ORDER BY revenue DESC;


-- ---------------------------------------------------------------------
-- Q2. How do customer order patterns vary by city or country?
-- Answer: USA and Germany lead on revenue (38% together) because they have the most customers
--         (13 and 11). Austria, Sweden and Ireland have very few customers (2, 2 and 1), but
--         each orders very often (18–20 orders per customer).
-- ---------------------------------------------------------------------
-- By country
SELECT Country,
       COUNT(DISTINCT CustomerID)                                       AS customers,
       COUNT(DISTINCT OrderID)                                          AS orders,
       SUM(LineRevenue)                                                 AS revenue,
       ROUND(100 * SUM(LineRevenue) / SUM(SUM(LineRevenue)) OVER (), 1) AS pct_revenue,
       ROUND(COUNT(DISTINCT OrderID) / COUNT(DISTINCT CustomerID), 1)   AS orders_per_customer,
       ROUND(SUM(LineRevenue) / COUNT(DISTINCT OrderID), 2)             AS avg_order_value
FROM v_sales
GROUP BY Country
ORDER BY revenue DESC;

-- By city
SELECT City, Country,
       COUNT(DISTINCT CustomerID) AS customers,
       COUNT(DISTINCT OrderID)    AS orders,
       SUM(LineRevenue)           AS revenue
FROM v_sales
GROUP BY City, Country
ORDER BY revenue DESC;


-- ---------------------------------------------------------------------
-- Q3. Can we cluster customers based on total spend, order count, and preferred categories?
-- Answer: Yes. Using spend and order count against their averages, customers fall into 4 clear
--         segments. 27 Champions (30% of customers) bring 72.3% of revenue; 47 Occasional
--         buyers (53% of customers) bring only 14.8%.
-- ---------------------------------------------------------------------
-- Customers with segment and preferred category
WITH c AS (                                   -- one row per customer: orders and spend
  SELECT CustomerID, CompanyName, Country,
         COUNT(DISTINCT OrderID) AS orders,
         SUM(LineRevenue)        AS spend
  FROM v_sales
  GROUP BY CustomerID, CompanyName, Country
),
cat AS (                                      -- rank each customer's categories by spend
  SELECT CustomerID, CategoryName,
         ROW_NUMBER() OVER (PARTITION BY CustomerID
                            ORDER BY SUM(LineRevenue) DESC) AS rn
  FROM v_sales
  GROUP BY CustomerID, CategoryName
)
SELECT c.CustomerID, c.CompanyName, c.Country, c.orders, c.spend,
       cat.CategoryName AS preferred_category,
       CASE
         WHEN c.orders >  (SELECT AVG(orders) FROM c) AND c.spend >  (SELECT AVG(spend) FROM c) THEN '1. Champions'
         WHEN c.orders <= (SELECT AVG(orders) FROM c) AND c.spend >  (SELECT AVG(spend) FROM c) THEN '2. Big-ticket buyers'
         WHEN c.orders >  (SELECT AVG(orders) FROM c) AND c.spend <= (SELECT AVG(spend) FROM c) THEN '3. Frequent small buyers'
         ELSE '4. Occasional buyers'
       END AS segment
FROM c
JOIN cat ON cat.CustomerID = c.CustomerID AND cat.rn = 1    -- keep only the top category
ORDER BY segment, c.spend DESC;


-- ---------------------------------------------------------------------
-- Q4. Which product categories or products contribute most to order revenue?
-- Answer: Beverages is the top category (21.2% of revenue), followed by Dairy Products
--         (18.5%). Côte de Blaye is the top product (11.2% of revenue), followed by Thüringer
--         Rostbratwurst (6.4%) and Raclette Courdavault (5.6%).
-- ---------------------------------------------------------------------
-- By category
SELECT CategoryName,
       COUNT(DISTINCT ProductID)                                        AS products,
       SUM(Quantity)                                                    AS units,
       SUM(LineRevenue)                                                 AS revenue,
       ROUND(100 * SUM(LineRevenue) / SUM(SUM(LineRevenue)) OVER (), 1) AS pct_revenue,
       ROUND(SUM(LineRevenue) / COUNT(DISTINCT ProductID), 2)           AS revenue_per_product
FROM v_sales
GROUP BY CategoryName
ORDER BY revenue DESC;

-- By product
WITH p AS (
  SELECT ProductID, ProductName, CategoryName,
         SUM(Quantity)    AS units,
         SUM(LineRevenue) AS revenue
  FROM v_sales
  GROUP BY ProductID, ProductName, CategoryName
)
SELECT p.ProductName, p.CategoryName, pr.ProductStatus,
       p.units, p.revenue,
       ROUND(100 * p.revenue / SUM(p.revenue) OVER (), 2) AS pct_revenue,
       ROUND(100 * SUM(p.revenue) OVER (ORDER BY p.revenue DESC)
                 / SUM(p.revenue) OVER (), 1)             AS cumulative_pct
FROM p
JOIN clean_products pr ON pr.ProductID = p.ProductID
ORDER BY p.revenue DESC;


-- ---------------------------------------------------------------------
-- Q5. Are there any correlations between orders and customer location or product category?
-- Answer: Location – countries with more customers place more orders (correlation 0.95 across
--         21 countries); the country itself matters less than how many customers it has.
--         Category – categories with more products appear in more orders (correlation 0.80);
--         Beverages is in 42.7% of all orders.
-- ---------------------------------------------------------------------
-- By country
SELECT Country,
       COUNT(DISTINCT CustomerID) AS customers,
       COUNT(DISTINCT OrderID)    AS orders,
       SUM(LineRevenue)           AS revenue
FROM v_sales
GROUP BY Country
ORDER BY orders DESC;

-- By category
SELECT CategoryName,
       COUNT(DISTINCT ProductID)                     AS products,
       COUNT(DISTINCT OrderID)                       AS orders,
       ROUND(100 * COUNT(DISTINCT OrderID) / 830, 1) AS pct_of_orders
FROM v_sales
GROUP BY CategoryName
ORDER BY orders DESC;

-- Category mix by country
(SELECT Country,
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Beverages'      THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1) AS `Beverages`,
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Dairy Products' THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1) AS `Dairy Products`,
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Confections'    THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1) AS `Confections`,
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Meat/Poultry'   THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1) AS `Meat/Poultry`,
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Seafood'        THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1) AS `Seafood`,
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Condiments'     THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1) AS `Condiments`,
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Produce'        THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1) AS `Produce`,
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Grains/Cereals' THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1) AS `Grains/Cereals`
 FROM v_sales
 GROUP BY Country
 HAVING COUNT(DISTINCT OrderID) >= 30
 ORDER BY SUM(LineRevenue) DESC
 LIMIT 100)
UNION ALL
(SELECT 'All countries',
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Beverages'      THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1),
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Dairy Products' THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1),
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Confections'    THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1),
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Meat/Poultry'   THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1),
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Seafood'        THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1),
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Condiments'     THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1),
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Produce'        THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1),
       ROUND(100 * SUM(CASE WHEN CategoryName = 'Grains/Cereals' THEN LineRevenue ELSE 0 END) / SUM(LineRevenue), 1)
 FROM v_sales);


-- ---------------------------------------------------------------------
-- Q6. How frequently do different customer segments place orders?
-- Answer: Champions order most often: every 43 days on average, against 60 days for Frequent
--         small buyers, 74 for Big-ticket buyers and 113 for Occasional buyers. Occasional
--         buyers are also the least recent: 75 days since their last order on average, and 12
--         of the 47 have not ordered for more than 90 days.
-- ---------------------------------------------------------------------
-- Customers with segment and order frequency
WITH c AS (                                   -- one row per customer
  SELECT CustomerID, CompanyName,
         COUNT(DISTINCT OrderID) AS orders,
         SUM(LineRevenue)        AS spend,
         MIN(OrderDate)          AS first_order,
         MAX(OrderDate)          AS last_order
  FROM v_sales
  GROUP BY CustomerID, CompanyName
)
SELECT CustomerID, CompanyName,
       CASE                                   -- same segments as Q3
         WHEN orders >  (SELECT AVG(orders) FROM c) AND spend >  (SELECT AVG(spend) FROM c) THEN '1. Champions'
         WHEN orders <= (SELECT AVG(orders) FROM c) AND spend >  (SELECT AVG(spend) FROM c) THEN '2. Big-ticket buyers'
         WHEN orders >  (SELECT AVG(orders) FROM c) AND spend <= (SELECT AVG(spend) FROM c) THEN '3. Frequent small buyers'
         ELSE '4. Occasional buyers'
       END                                                                AS segment,
       orders, first_order, last_order,
       ROUND(DATEDIFF(last_order, first_order) / NULLIF(orders - 1, 0), 1) AS avg_days_between_orders,
       DATEDIFF('1996-06-05', last_order)                                 AS days_since_last_order
FROM c
ORDER BY segment, avg_days_between_orders;


-- ---------------------------------------------------------------------
-- Q7. What is the geographic and title-wise distribution of employees?
-- Answer: Northwind has two sales offices: the USA with 5 employees (Seattle area: Seattle,
--         Tacoma, Kirkland, Redmond) and the UK with 4 (all in London). 6 of the 9 employees
--         are Sales Representatives, 3 in each country.
-- ---------------------------------------------------------------------
-- Employees
SELECT FullName, Title, City, Country, HireDate
FROM clean_employees
ORDER BY Country, City, FullName;


-- ---------------------------------------------------------------------
-- Q8. What trends can we observe in hire dates across employee titles?
-- Answer: Hiring was steady: 3 people a year in 1992, 1993 and 1994. The US team was hired
--         first (1992–93, including the Vice President, Sales in August 1992); the UK team was
--         built from October 1993, starting with the Sales Manager and a representative on the
--         same day.
-- ---------------------------------------------------------------------
-- Employees by hire date
SELECT FullName, Title, Country, HireDate,
       YEAR(HireDate)                            AS hire_year,
       TIMESTAMPDIFF(YEAR, BirthDate, HireDate)  AS age_at_hire,
       TIMESTAMPDIFF(YEAR, HireDate, '1996-06-05') AS tenure_years   -- at the last order date
FROM clean_employees
ORDER BY HireDate;


-- ---------------------------------------------------------------------
-- Q9. What patterns exist in employee title and courtesy title distributions?
-- Answer: Ms. is the most common courtesy title (4 of 9), then Mr. (3), Mrs. (1) and Dr. (1).
--         Sales Representatives hold every courtesy title except Dr. (Ms. 3, Mr. 2, Mrs. 1);
--         each other job title has one holder, and the Vice President, Sales is the only Dr.
-- ---------------------------------------------------------------------
-- Employees with title, courtesy title and manager
SELECT FullName, Title, TitleOfCourtesy, ManagerName
FROM clean_employees
ORDER BY Title, TitleOfCourtesy, FullName;


-- ---------------------------------------------------------------------
-- Q10. Are there correlations between product pricing, stock levels, and sales performance?
-- Answer: Price does not change how many units sell: the correlation between list price and
--         units sold is −0.04 (none). Revenue follows price (0.87) because premium products
--         earn more per unit; even without Côte de Blaye it is 0.71.
-- ---------------------------------------------------------------------
-- Products with price, stock and sales
SELECT p.ProductName, c.CategoryName, p.ProductStatus,
       p.UnitPrice                      AS list_price,
       p.UnitsInStock                   AS units_in_stock,
       COALESCE(SUM(d.Quantity), 0)     AS units_sold,
       COALESCE(SUM(d.LineRevenue), 0)  AS revenue
FROM clean_products p
JOIN clean_categories c         ON c.CategoryID = p.CategoryID
LEFT JOIN clean_order_details d ON d.ProductID  = p.ProductID
GROUP BY p.ProductID, p.ProductName, c.CategoryName, p.ProductStatus, p.UnitPrice, p.UnitsInStock
ORDER BY revenue DESC;


-- ---------------------------------------------------------------------
-- Q11. How does product demand change over months or seasons?
-- Answer: Demand grew strongly: units sold rose from 1,100–2,600 a month in 1994–95 to 4,957
--         in May 1996; January–May units were up 75.6% on 1995. Growth was uneven across
--         categories: Seafood (+187%) and Beverages (+151%) grew fastest, Meat/Poultry slowest
--         (+19%).
-- ---------------------------------------------------------------------
-- Same months by category
SELECT CategoryName,
       SUM(CASE WHEN OrderYear = 1995 THEN Quantity ELSE 0 END) AS units_jan_may_1995,
       SUM(CASE WHEN OrderYear = 1996 THEN Quantity ELSE 0 END) AS units_jan_may_1996
FROM v_sales
WHERE OrderMonth BETWEEN 1 AND 5
  AND OrderYear IN (1995, 1996)
GROUP BY CategoryName
ORDER BY units_jan_may_1996 DESC;

-- By month
SELECT DATE_FORMAT(MIN(OrderDate), '%Y-%m') AS month,
       COUNT(DISTINCT OrderID)              AS orders,
       SUM(Quantity)                        AS units,
       SUM(LineRevenue)                     AS revenue,
       MIN(DAY(OrderDate))                  AS first_day,
       MAX(DAY(OrderDate))                  AS last_day
FROM v_sales
GROUP BY OrderYear, OrderMonth
ORDER BY OrderYear, OrderMonth;


-- ---------------------------------------------------------------------
-- Q12. Can we identify anomalies in product sales or revenue performance?
-- Answer: Monthly revenue: 5 months are flagged, but only June 1996 is a true anomaly (−89%,
--         only 1–5 June recorded); the others are the 1994 start-up and the 1996 growth surge.
--         24 product-months sold far above their usual level: 14 fall in the 1996 growth surge
--         and 6 are a single large order, e.g. Chocolade in February 1995 (one order of 70
--         units against about 6 a month).
-- ---------------------------------------------------------------------
-- Monthly revenue: same query as Q11, "By month"

-- Product-month spikes
WITH sales AS (                                -- units per product per month (one pass over the data)
  SELECT ProductID, OrderYear, OrderMonth,
         SUM(Quantity)           AS units,
         COUNT(DISTINCT OrderID) AS orders,
         MAX(Quantity)           AS largest_order_units
  FROM v_sales
  WHERE NOT (OrderYear = 1996 AND OrderMonth = 6)   -- June 1996 has only 1–5 June
  GROUP BY ProductID, OrderYear, OrderMonth
),
months AS (SELECT DISTINCT OrderYear, OrderMonth FROM sales),   -- the 22 complete months
grid AS (                                      -- every product x every month, 0 when nothing sold
  SELECT p.ProductID, p.ProductName, m.OrderYear, m.OrderMonth,
         COALESCE(s.units, 0) AS units, s.orders, s.largest_order_units
  FROM clean_products p
  CROSS JOIN months m
  LEFT JOIN sales s ON s.ProductID  = p.ProductID
                   AND s.OrderYear  = m.OrderYear
                   AND s.OrderMonth = m.OrderMonth
),
z AS (                                         -- compare each month with that product's own usual level
  SELECT ProductName, OrderYear, OrderMonth, units, orders, largest_order_units,
         AVG(units)        OVER (PARTITION BY ProductID) AS avg_units,
         STDDEV_POP(units) OVER (PARTITION BY ProductID) AS sd_units
  FROM grid
)
SELECT ProductName,
       CONCAT(OrderYear, '-', LPAD(OrderMonth, 2, '0')) AS month,
       units,
       ROUND(avg_units, 1)                      AS usual_units_per_month,
       ROUND((units - avg_units) / sd_units, 1) AS z_score,
       orders,
       largest_order_units
FROM z
WHERE (units - avg_units) / sd_units > 3
ORDER BY z_score DESC;

-- Business-rule checks
-- 1. Discounts outside the usual 5% steps
SELECT OrderID, COUNT(*) AS odd_discount_lines, SUM(UnitPrice * Quantity * Discount) AS discount_value
FROM clean_order_details
WHERE Discount NOT IN (0, 0.05, 0.10, 0.15, 0.20, 0.25)
GROUP BY OrderID;                                             -- 11077: 8 lines, 12.58

-- 2. Freight far above the usual share of order value
SELECT OrderID, CustomerID, order_value, Freight,
       ROUND(100 * Freight / order_value, 1) AS freight_pct
FROM v_orders
ORDER BY Freight / order_value DESC
LIMIT 3;                                                      -- 10983: 91.2%

-- 3. Orders dated before the employee was hired
SELECT e.FullName, e.HireDate, COUNT(*) AS orders, MIN(o.OrderDate) AS first_order
FROM clean_orders o
JOIN clean_employees e ON e.EmployeeID = o.EmployeeID
WHERE o.OrderDate < e.HireDate
GROUP BY e.FullName, e.HireDate;                              -- Anne Dodsworth: 3

-- 4. Lines charged below today's list price
SELECT SUM(d.UnitPrice < p.UnitPrice)                 AS lines_below_list,
       SUM(ROUND(d.UnitPrice / p.UnitPrice, 2) = 0.80) AS lines_at_80_pct,
       MAX(CASE WHEN d.UnitPrice < p.UnitPrice THEN o.OrderDate END) AS last_date_below_list
FROM clean_order_details d
JOIN clean_products p ON p.ProductID = d.ProductID
JOIN clean_orders   o ON o.OrderID   = d.OrderID;              -- 658 | 628 | 1995-05-05


-- ---------------------------------------------------------------------
-- Q13. Are there any regional trends in supplier distribution and pricing?
-- Answer: Suppliers are concentrated in Europe: 17 of 29 suppliers (59%) and 43 of 77
--         products. North America has 6 suppliers, Asia-Pacific 5 and South America 1. By
--         country, the USA has the most suppliers (4), followed by Germany and France (3
--         each).
-- ---------------------------------------------------------------------
-- By supplier country
SELECT s.Country,
       CASE WHEN s.Country IN ('USA', 'Canada')                   THEN 'North America'
            WHEN s.Country IN ('Brazil')                          THEN 'South America'
            WHEN s.Country IN ('Japan', 'Singapore', 'Australia') THEN 'Asia-Pacific'
            ELSE 'Europe' END                 AS world_region,   -- not "region": suppliers already has a Region column
       COUNT(DISTINCT s.SupplierID)           AS suppliers,
       COUNT(p.ProductID)                     AS products,
       ROUND(AVG(p.UnitPrice), 2)             AS avg_list_price,
       MIN(p.UnitPrice)                       AS min_list_price,
       MAX(p.UnitPrice)                       AS max_list_price
FROM clean_suppliers s
JOIN clean_products  p ON p.SupplierID = s.SupplierID
GROUP BY s.Country, world_region
ORDER BY suppliers DESC, products DESC;


-- ---------------------------------------------------------------------
-- Q14. How are suppliers distributed across different product categories?
-- Answer: Most suppliers specialise: 19 of 29 supply a single category; only Pavlova, Ltd.
--         (Australia) and Plutzer Lebensmittelgroßmärkte AG (Germany) cover 5 categories.
--         Beverages, Condiments and Seafood have the most suppliers (8 each); Dairy Products
--         has the fewest (4 suppliers for 10 products).
-- ---------------------------------------------------------------------
-- By category
SELECT c.CategoryName,
       COUNT(DISTINCT p.SupplierID)                                   AS suppliers,
       COUNT(p.ProductID)                                             AS products,
       ROUND(COUNT(p.ProductID) / COUNT(DISTINCT p.SupplierID), 1)    AS products_per_supplier
FROM clean_products p
JOIN clean_categories c ON c.CategoryID = p.CategoryID
GROUP BY c.CategoryName
ORDER BY suppliers DESC, products DESC;

-- By supplier
SELECT s.CompanyName                                               AS supplier,
       s.Country,
       COUNT(DISTINCT p.CategoryID)                                AS categories,
       COUNT(p.ProductID)                                          AS products,
       GROUP_CONCAT(DISTINCT c.CategoryName ORDER BY c.CategoryName SEPARATOR ', ') AS category_list
FROM clean_suppliers s
JOIN clean_products   p ON p.SupplierID = s.SupplierID
JOIN clean_categories c ON c.CategoryID = p.CategoryID
GROUP BY s.SupplierID, s.CompanyName, s.Country
ORDER BY categories DESC, products DESC, supplier;


-- ---------------------------------------------------------------------
-- Q15. How do supplier pricing and categories relate across different regions?
-- Answer: Europe supplies the widest range and the premium Beverages: average 57.38 over 6
--         products, against 15.33 in North America (3 products). Asia-Pacific is the priciest
--         region for Seafood (33.17 vs 17.23 in Europe); Condiments cost about the same in
--         North America (24.99) and Asia-Pacific (26.28).
-- ---------------------------------------------------------------------
-- Average list price
WITH x AS (
  SELECT CASE WHEN s.Country IN ('USA', 'Canada')                   THEN 'North America'
              WHEN s.Country IN ('Brazil')                          THEN 'South America'
              WHEN s.Country IN ('Japan', 'Singapore', 'Australia') THEN 'Asia-Pacific'
              ELSE 'Europe' END AS world_region,
         c.CategoryName, p.UnitPrice
  FROM clean_products p
  JOIN clean_suppliers  s ON s.SupplierID = p.SupplierID
  JOIN clean_categories c ON c.CategoryID = p.CategoryID
)
SELECT world_region,
       ROUND(AVG(CASE WHEN CategoryName = 'Beverages'      THEN UnitPrice END), 2) AS `Beverages`,
       ROUND(AVG(CASE WHEN CategoryName = 'Condiments'     THEN UnitPrice END), 2) AS `Condiments`,
       ROUND(AVG(CASE WHEN CategoryName = 'Confections'    THEN UnitPrice END), 2) AS `Confections`,
       ROUND(AVG(CASE WHEN CategoryName = 'Dairy Products' THEN UnitPrice END), 2) AS `Dairy Products`,
       ROUND(AVG(CASE WHEN CategoryName = 'Grains/Cereals' THEN UnitPrice END), 2) AS `Grains/Cereals`,
       ROUND(AVG(CASE WHEN CategoryName = 'Meat/Poultry'   THEN UnitPrice END), 2) AS `Meat/Poultry`,
       ROUND(AVG(CASE WHEN CategoryName = 'Produce'        THEN UnitPrice END), 2) AS `Produce`,
       ROUND(AVG(CASE WHEN CategoryName = 'Seafood'        THEN UnitPrice END), 2) AS `Seafood`
FROM x
GROUP BY world_region
ORDER BY world_region;

-- Number of products
WITH x AS (
  SELECT CASE WHEN s.Country IN ('USA', 'Canada')                   THEN 'North America'
              WHEN s.Country IN ('Brazil')                          THEN 'South America'
              WHEN s.Country IN ('Japan', 'Singapore', 'Australia') THEN 'Asia-Pacific'
              ELSE 'Europe' END AS world_region,
         c.CategoryName
  FROM clean_products p
  JOIN clean_suppliers  s ON s.SupplierID = p.SupplierID
  JOIN clean_categories c ON c.CategoryID = p.CategoryID
)
SELECT world_region,
       SUM(CategoryName = 'Beverages')      AS `Beverages`,
       SUM(CategoryName = 'Condiments')     AS `Condiments`,
       SUM(CategoryName = 'Confections')    AS `Confections`,
       SUM(CategoryName = 'Dairy Products') AS `Dairy Products`,
       SUM(CategoryName = 'Grains/Cereals') AS `Grains/Cereals`,
       SUM(CategoryName = 'Meat/Poultry')   AS `Meat/Poultry`,
       SUM(CategoryName = 'Produce')        AS `Produce`,
       SUM(CategoryName = 'Seafood')        AS `Seafood`
FROM x
GROUP BY world_region
ORDER BY world_region;
