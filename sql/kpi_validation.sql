/* KPI validation for the Superstore Sales dashboard (SQL Server)
   Source table: dbo.SuperStoreOrders, imported from data/SuperStoreOrders.csv
   Each query checks a number shown in the Power BI report and the README. */

-- 0. Clean view: sales is stored as text with a thousands separator ("1,648")
CREATE OR ALTER VIEW dbo.v_SuperStoreOrders_clean AS
SELECT
    order_id, order_date, ship_date, customer_name, segment,
    country, category, sub_category, product_name,
    TRY_CONVERT(decimal(18,2), REPLACE(sales, ',', '')) AS sales,
    CAST(profit   AS decimal(18,2)) AS profit,
    CAST(discount AS float)         AS discount,
    quantity
FROM dbo.SuperStoreOrders;
GO
-- Comment: the separator is removed once here, so all queries below
-- work with numeric sales and profit and stay short.

-- 1. Data quality: rows where sales failed to convert
SELECT COUNT(*) AS failed_sales_rows
FROM dbo.v_SuperStoreOrders_clean
WHERE sales IS NULL;
-- Comment: expected 0. Confirms that every sales value, including
-- values of 1,000 and above, was converted to a number.

-- 2. Total Sales, Total Profit, Profit Margin
SELECT
    SUM(sales)  AS total_sales,
    SUM(profit) AS total_profit,
    CAST(SUM(profit) * 100.0 / NULLIF(SUM(sales), 0) AS decimal(10,2)) AS profit_margin_pct
FROM dbo.v_SuperStoreOrders_clean;
-- Comment: expected $12.64M sales, $1.47M profit, 11.62% margin,
-- matching the KPI cards on the KPI & Trend page.

-- 3. Orders, Customers, Average Order Value, Avg Discount, Quantity
SELECT
    COUNT(DISTINCT order_id)      AS total_orders,
    COUNT(DISTINCT customer_name) AS unique_customers,
    CAST(SUM(sales) / NULLIF(COUNT(DISTINCT order_id), 0) AS decimal(18,2)) AS avg_order_value,
    ROUND(AVG(discount) * 100, 2) AS avg_discount_pct,
    SUM(quantity)                 AS total_quantity
FROM dbo.v_SuperStoreOrders_clean;
-- Comment: expected 25,035 orders and 795 customers. order_id repeats
-- across order lines, so orders are counted as distinct IDs.

-- 4. Sales and profit by segment
SELECT segment, SUM(sales) AS total_sales, SUM(profit) AS total_profit
FROM dbo.v_SuperStoreOrders_clean
GROUP BY segment
ORDER BY total_sales DESC;
-- Comment: Consumer should be first with about $6.51M sales and
-- $749K profit, as on the Customer Analysis page.

-- 5. Sales and profit by category
SELECT category, SUM(sales) AS total_sales, SUM(profit) AS total_profit
FROM dbo.v_SuperStoreOrders_clean
GROUP BY category
ORDER BY total_sales DESC;
-- Comment: Technology and Furniture lead on sales, while Furniture has
-- the lowest margin (about 7% vs about 14% for the other two).
