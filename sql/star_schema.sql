/* Star schema for the Superstore Sales dashboard (SQL Server)
   Builds the same tables as the Power BI model, so Power BI only has to load them:
     Fact: dbo.Fact_SuperStoreOrders
     Dims: dbo.Dim_Customer, dbo.Dim_Product, dbo.Dim_Geography, dbo.Calendar
   Column names match the Power BI model, so the DAX measures keep working.
   Run this file once before sql/kpi_validation.sql. */

-- 0. Staging: one clean, typed copy of the source table
CREATE OR ALTER VIEW dbo.v_SuperStoreOrders_clean AS
SELECT
    order_id,
    COALESCE(TRY_CONVERT(date, order_date, 103), TRY_CONVERT(date, order_date, 105)) AS order_date,
    COALESCE(TRY_CONVERT(date, ship_date, 103),  TRY_CONVERT(date, ship_date, 105))  AS ship_date,
    ship_mode, order_priority,
    customer_name, segment,
    product_id, product_name, category, sub_category,
    country, state, market, region,
    TRY_CONVERT(decimal(18,2), REPLACE(sales, ',', '')) AS sales,
    CAST(profit        AS decimal(18,4)) AS profit,
    CAST(quantity      AS int)           AS quantity,
    CAST(discount      AS decimal(9,4))  AS discount,
    CAST(shipping_cost AS decimal(18,2)) AS shipping_cost
FROM dbo.SuperStoreOrders;
GO
-- Comment: same role as Orders_Raw in Power Query. Sales loses its
-- thousands separator, and dates are read day-first (both 1/6/2011 and
-- 13-01-2011 appear in the source).

-- 1. Dim_Customer: one row per customer
CREATE OR ALTER VIEW dbo.Dim_Customer AS
SELECT
    ROW_NUMBER() OVER (ORDER BY customer_name, segment) AS CustomerKey,
    customer_name, segment
FROM (SELECT DISTINCT customer_name, segment
      FROM dbo.v_SuperStoreOrders_clean) AS c;
GO
-- Comment: 795 rows. CustomerKey is a surrogate key, the same idea as
-- Table.AddIndexColumn in Power Query.

-- 2. Dim_Product: one row per product
CREATE OR ALTER VIEW dbo.Dim_Product AS
SELECT
    ROW_NUMBER() OVER (ORDER BY product_id, product_name, category, sub_category) AS ProductKey,
    product_id, product_name, category, sub_category
FROM (SELECT DISTINCT product_id, product_name, category, sub_category
      FROM dbo.v_SuperStoreOrders_clean) AS p;
GO
-- Comment: 10,768 rows. product_id alone is not unique (one ID can have
-- several names), so the key is built from all four columns.

-- 3. Dim_Geography: one row per location
CREATE OR ALTER VIEW dbo.Dim_Geography AS
SELECT
    ROW_NUMBER() OVER (ORDER BY country, state, market, region) AS GeoKey,
    country, state, market, region
FROM (SELECT DISTINCT country, state, market, region
      FROM dbo.v_SuperStoreOrders_clean) AS g;
GO
-- Comment: 1,126 rows. Some countries belong to more than one region,
-- so country alone cannot be the key.

-- 4. Calendar: one row per day for every year in the data
CREATE OR ALTER VIEW dbo.Calendar AS
WITH digits AS (
    SELECT n FROM (VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) AS d(n)
),
numbers AS (
    SELECT a.n + 10 * b.n + 100 * c.n + 1000 * d.n AS n
    FROM digits a CROSS JOIN digits b CROSS JOIN digits c CROSS JOIN digits d
),
bounds AS (
    SELECT DATEFROMPARTS(YEAR(MIN(order_date)), 1, 1)   AS start_date,
           DATEFROMPARTS(YEAR(MAX(order_date)), 12, 31) AS end_date
    FROM dbo.v_SuperStoreOrders_clean
),
dates AS (
    SELECT DATEADD(day, n.n, b.start_date) AS [Date]
    FROM numbers n CROSS JOIN bounds b
    WHERE DATEADD(day, n.n, b.start_date) <= b.end_date
)
SELECT
    [Date],
    YEAR([Date])                             AS [Year],
    'Q' + CAST(DATEPART(quarter, [Date]) AS varchar(1)) AS [Quarter],
    MONTH([Date])                            AS [Month Number],
    FORMAT([Date], 'MMM', 'en-US')           AS [Month],
    FORMAT([Date], 'yyyy-MM')                AS [Year-Month]
FROM dates;
GO
-- Comment: 1,461 days (2011-01-01 to 2014-12-31), with the same columns
-- as the Power Query Calendar. Mark it as a date table in Power BI.

-- 5. Fact_SuperStoreOrders: one row per order line, numbers + keys only
CREATE OR ALTER VIEW dbo.Fact_SuperStoreOrders AS
SELECT
    s.order_id,
    s.order_date,
    s.ship_date,
    s.ship_mode,
    s.order_priority,
    s.sales         AS sales_number,
    s.discount      AS discount_number,
    s.quantity      AS quantity_number,
    s.shipping_cost AS shipping_cost_number,
    s.profit        AS profit_number,
    c.CustomerKey,
    p.ProductKey,
    g.GeoKey
FROM dbo.v_SuperStoreOrders_clean AS s
JOIN dbo.Dim_Customer  AS c ON c.customer_name = s.customer_name
                           AND c.segment       = s.segment
JOIN dbo.Dim_Product   AS p ON p.product_id    = s.product_id
                           AND p.product_name  = s.product_name
                           AND p.category      = s.category
                           AND p.sub_category  = s.sub_category
JOIN dbo.Dim_Geography AS g ON g.country       = s.country
                           AND g.state         = s.state
                           AND g.market        = s.market
                           AND g.region        = s.region;
GO
-- Comment: 51,290 rows. Descriptive text moves to the dimensions and the
-- fact keeps measures and keys. In Power BI relate:
--   CustomerKey -> Dim_Customer, ProductKey -> Dim_Product,
--   GeoKey -> Dim_Geography, order_date -> Calendar[Date]
-- (one-to-many, single direction).
