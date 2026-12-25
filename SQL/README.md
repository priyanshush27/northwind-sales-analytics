# SQL

The MySQL 8.0 scripts behind this project, numbered in the order they run.

| Order | File | What it does |
|---|---|---|
| 1 | [`01_data_checks`](https://github.com/priyanshush27/northwind-sales-analytics/tree/main/SQL/01_data_checks) | Read-only checks on six raw tables: duplicates, missing values, orphan keys, stray spaces, date logic and formats |
| 2 | [`02_data_cleaning.sql`](02_data_cleaning.sql) | Builds the eight `clean_` tables, then validates row counts and control totals. Raw tables are never changed |
| 3 | [`03_create_views.sql`](03_create_views.sql) | Creates two views: `v_sales` (one row per order line) and `v_orders` (one row per order) |
| 4 | [`04_analysis_queries.sql`](04_analysis_queries.sql) | Answers the 15 business questions, each with its question and a short answer above the query |
| 5 | [`05_extra_analysis.sql`](05_extra_analysis.sql) | Seven extra analyses: growth, price effect, new customers, employees, shippers, discounts and order size |

## Techniques used

| Technique | Where to see it |
|---|---|
| Window functions | Running share of revenue in Q4, top category per customer in Q3 |
| CTEs (`WITH`) | Customer segments in Q3, a five-step spike check in Q12 |
| Cohort analysis | New customers by quarter and how many still order, in X3 |
| Anomaly detection | Product-months more than 3 standard deviations above normal, in Q12 |
| Self-join | Each employee's manager name, in `02_data_cleaning.sql` |
| Text cleaning | `REGEXP_REPLACE` and `TRIM` for line breaks and hidden spaces, in `02_data_cleaning.sql` |

## A hidden problem worth noting

One supplier's country was stored as `'Sweden '`, with a space at the end. MySQL ignores that space when grouping, so it showed 16 countries, but Excel and Power BI would have shown 17. [`suppliers_checks.sql`](01_data_checks/suppliers_checks.sql) finds it by comparing the exact stored text, and the cleaning script fixes it.

## Run it yourself

1. Import the eight raw Northwind tables into a database named `northwind`. The data files are not included in this repository.
2. Run the files in the order above.
3. Compare your results with the expected values in the comments. Total revenue should be **1,265,793.04**.
