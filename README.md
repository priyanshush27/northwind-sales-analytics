# Northwind Traders – Sales Analytics

A capstone project analysing two years of sales for Northwind Traders, a speciality food company: 830 orders from August 1994 to June 1996. The data was cleaned in **MySQL**, explored in **Excel**, and turned into an interactive **Power BI** report that answers 15 business questions.


![Power BI report – Home page](screenshots/Northwind%20Traders%20-%20Sales%20Analytics.png)

## What's in this repository

| Folder | Contents |
|---|---|
| [`01_mece`](https://github.com/priyanshush27/northwind-sales-analytics/tree/main/01_mece) | MECE document: the analysis plan, data cleaning steps and project steps |
| [`SQL`](SQL/) | MySQL scripts: data checks, cleaning, views, and the queries behind all 15 questions and 7 extra analyses |
| [`02_Excel_eda`](https://github.com/priyanshush27/northwind-sales-analytics/tree/main/02_Excel_eda) | Excel EDA workbook: 15 questions, 7 extra analyses and an interactive dashboard |
| [`Powerbi`](https://github.com/priyanshush27/northwind-sales-analytics/tree/main/Powerbi) | Power BI report (.pbix) and a PDF export of all 8 pages |
| [`Presentation`](https://github.com/priyanshush27/northwind-sales-analytics/tree/main/Presentation) | Final presentation (15 slides) |
| [`screenshots`](https://github.com/priyanshush27/northwind-sales-analytics/tree/main/screenshots) | One image per report page |

## Key findings

- **Revenue grew 111% like for like** (January–May 1996 vs 1995), almost entirely from more orders (+99.4%); the average order grew only 5.8%.
- **Revenue is concentrated:** 27 Champion customers (30% of active customers) bring 72.3% of revenue.
- **New customers almost stopped:** only 8 joined after mid-1995; growth came from existing customers.
- **A typical order is small:** the median is 943 against an average of 1,525, yet orders of 2,000 or more bring 58% of revenue.
- **Shipping is mostly on time:** 4.6% of shipped orders were late; United Package is the slowest (9.2 days).

## Recommendations

1. Protect the Champions, starting with the two who have gone quiet.
2. Restart new-customer acquisition.
3. Grow the 12 frequent small buyers with bundles or volume deals.
4. Keep best sellers in stock and plan replacements for discontinued products.
5. Test moving more orders from United Package to Federal Shipping.

*Limits:* the data ends on 5 June 1996, contains no costs (so this is revenue, not profit), and some groups are small.

## How it was built

1. **MySQL** ([scripts](SQL/)): cleaned the 8 tables into new `clean_` tables (trimmed text, fixed dates, filled blank regions, added days to ship and delivery status), then validated row counts and control totals.
2. **Excel:** answered each question with SQL results and charts, plus an interactive dashboard with slicers.
3. **Power BI:** built a star-schema model with a Date table, 17 calculated columns and 32 DAX measures, then an 8-page report with navigation buttons.

Control totals match in all three tools: 830 orders, 2,155 order lines and 1,265,793.04 in revenue.

## Report pages

| Customers | Orders over time |
|---|---|
| ![Customers](screenshots/Customers.png) | ![Orders over time](screenshots/Orders%20over%20time.png) |
| **Products** | **Bonus: sales performance** |
| ![Products](screenshots/Products.png) | ![Bonus](screenshots/Bonus%20-%20sales%20performance.png) |

## How to open the files

- **Power BI report:** open the `.pbix` in [Power BI Desktop](https://www.microsoft.com/power-bi/desktop) (free, Windows). In Desktop, hold **Ctrl** and click a button to navigate between pages. The PDF shows every page without installing anything.
- **Excel workbook:** open in Excel and click **Enable Editing** so the slicers and the Show dropdown work.

## Data

Built on the Northwind sample database. The raw and cleaned data files are not included in this repository.

---

© 2026 Priyanshu. All rights reserved. Not for reuse without permission.
