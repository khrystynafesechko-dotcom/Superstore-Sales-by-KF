/* KPI validation for the Superstore Sales dashboard (SQL Server)
   Runs against the star schema from sql/star_schema.sql, the same model
   Power BI uses. Each query checks a number shown in the report and README. */

-- 1. Data quality: rows where sales or dates failed to convert
SELECT
    SUM(CASE WHEN sales      IS NULL THEN 1 ELSE 0 END) AS failed_sales_rows,
    SUM(CASE WHEN order_date IS NULL THEN 1 ELSE 0 END) AS failed_order_dates,
    SUM(CASE WHEN ship_date  IS NULL THEN 1 ELSE 0 END) AS failed_ship_dates
FROM dbo.v_SuperStoreOrders_clean;
-- Comment: expected 0 in every column. Confirms that sales of 1,000 and
-- above and both date formats were converted.

-- 2. Row counts: the fact must keep every source row
SELECT
    (SELECT COUNT(*) FROM dbo.SuperStoreOrders)      AS source_rows,
    (SELECT COUNT(*) FROM dbo.Fact_SuperStoreOrders) AS fact_rows,
    (SELECT COUNT(*) FROM dbo.Dim_Customer)          AS customers,
    (SELECT COUNT(*) FROM dbo.Dim_Product)           AS products,
    (SELECT COUNT(*) FROM dbo.Dim_Geography)         AS locations,
    (SELECT COUNT(*) FROM dbo.Calendar)              AS calendar_days;
-- Comment: expected 51,290 = 51,290, then 795, 10,768, 1,126 and 1,461.
-- If fact_rows is lower, some rows did not find a matching dimension key.

-- 3. Total Sales, Total Profit, Profit Margin
SELECT
    SUM(sales_number)  AS total_sales,
    SUM(profit_number) AS total_profit,
    CAST(SUM(profit_number) * 100.0 / NULLIF(SUM(sales_number), 0) AS decimal(10,2)) AS profit_margin_pct
FROM dbo.Fact_SuperStoreOrders;
-- Comment: expected $12.64M sales, $1.47M profit, 11.62% margin,
-- matching the KPI cards on the KPI & Trend page.

-- 4. Orders, Customers, Average Order Value, Avg Discount, Quantity
SELECT
    COUNT(DISTINCT order_id)    AS total_orders,
    COUNT(DISTINCT CustomerKey) AS unique_customers,
    CAST(SUM(sales_number) / NULLIF(COUNT(DISTINCT order_id), 0) AS decimal(18,2)) AS avg_order_value,
    CAST(AVG(discount_number) * 100 AS decimal(10,2)) AS avg_discount_pct,
    SUM(quantity_number)        AS total_quantity
FROM dbo.Fact_SuperStoreOrders;
-- Comment: expected 25,035 orders and 795 customers. order_id repeats
-- across order lines, so orders are counted as distinct IDs.

-- 5. Sales and profit by segment
SELECT c.segment, SUM(f.sales_number) AS total_sales, SUM(f.profit_number) AS total_profit
FROM dbo.Fact_SuperStoreOrders AS f
JOIN dbo.Dim_Customer AS c ON c.CustomerKey = f.CustomerKey
GROUP BY c.segment
ORDER BY total_sales DESC;
-- Comment: Consumer should be first with about $6.51M sales and
-- $749K profit, as on the Customer Analysis page.

-- 6. Sales and profit by category
SELECT p.category, SUM(f.sales_number) AS total_sales, SUM(f.profit_number) AS total_profit
FROM dbo.Fact_SuperStoreOrders AS f
JOIN dbo.Dim_Product AS p ON p.ProductKey = f.ProductKey
GROUP BY p.category
ORDER BY total_sales DESC;
-- Comment: Technology and Furniture lead on sales, while Furniture has
-- the lowest margin (about 7% vs about 14% for the other two).
