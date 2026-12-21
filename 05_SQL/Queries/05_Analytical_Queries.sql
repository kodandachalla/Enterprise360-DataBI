-- Enterprise 360 | Task 5: six required queries plus full-warehouse BQ2.
-- Q numbers follow the report sections. BQ numbers refer to Table 2.
-- Execute in enterprise_360 after successful Task 4 ETL.
BEGIN TRANSACTION READ ONLY;
SET LOCAL search_path TO dw, pg_catalog;

\echo 'Q1 [BQ1] - ROLLUP: What are revenue and profit by year, quarter and month?'
-- Roll up months to quarters, years and the grand total.
SELECT d.sales_year, d.quarter_number, d.month_number,
       CASE GROUPING(d.sales_year, d.quarter_number, d.month_number)
         WHEN 0 THEN 'Month' WHEN 1 THEN 'Quarter'
         WHEN 3 THEN 'Year' WHEN 7 THEN 'Grand total' END AS aggregation_level,
       SUM(f.net_revenue) AS revenue, SUM(f.gross_profit) AS profit
FROM fact_sales f JOIN dim_date d USING (date_key)
GROUP BY ROLLUP(d.sales_year, d.quarter_number, d.month_number)
ORDER BY d.sales_year NULLS LAST, d.quarter_number NULLS LAST,
         d.month_number NULLS LAST;

\echo 'Q2 [BQ3] - CUBE: How does profitability vary across customer categories and years?'
-- GROUPING distinguishes a subtotal from a missing category.
SELECT CASE WHEN GROUPING(c.category_name) = 1 THEN 'All categories'
            ELSE COALESCE(c.category_name, 'Unknown') END AS customer_category,
       d.sales_year, GROUPING(d.sales_year) AS all_years,
       SUM(f.net_revenue) AS revenue, SUM(f.gross_profit) AS profit,
       ROUND(100.0 * SUM(f.gross_profit) /
             NULLIF(SUM(f.net_revenue), 0), 2) AS margin_pct
FROM fact_sales f JOIN dim_date d USING (date_key)
JOIN dim_customer c ON c.customer_key = f.customer_key
GROUP BY CUBE(c.category_name, d.sales_year)
ORDER BY GROUPING(c.category_name), customer_category, d.sales_year NULLS LAST;

\echo 'Q3 [BQ3] - GROUPING SETS: What is performance by salesperson and customer category?'
-- Keep the salesperson and category totals separate.
SELECT CASE WHEN GROUPING(s.salesperson_name) = 1 THEN 'All salespersons'
            ELSE s.salesperson_name END AS salesperson,
       CASE WHEN GROUPING(c.category_name) = 1 THEN 'All categories'
            ELSE COALESCE(c.category_name, 'Unknown') END AS customer_category,
       CASE GROUPING(s.salesperson_key, c.category_name)
         WHEN 1 THEN 'Salesperson' WHEN 2 THEN 'Customer category'
         WHEN 3 THEN 'Grand total' END AS aggregation_level,
       SUM(f.net_revenue) AS revenue, SUM(f.gross_profit) AS profit
FROM fact_sales f JOIN dim_salesperson s USING (salesperson_key)
JOIN dim_customer c ON c.customer_key = f.customer_key
GROUP BY GROUPING SETS (
    (s.salesperson_key, s.salesperson_name), (c.category_name), ())
ORDER BY GROUPING(s.salesperson_key, c.category_name),
         revenue DESC, s.salesperson_key, customer_category;

\echo 'Q4 [BQ4] - DENSE_RANK: Which products have the top five revenue ranks each year?'
-- Rank products within each year. Equal revenues share a rank.
WITH yearly_product AS (
  SELECT d.sales_year, p.product_key, p.product_name, SUM(f.net_revenue) AS revenue
  FROM fact_sales f JOIN dim_date d USING (date_key)
  JOIN dim_product p USING (product_key)
  GROUP BY d.sales_year, p.product_key, p.product_name
), ranked AS (
  SELECT *, DENSE_RANK() OVER (
      PARTITION BY sales_year ORDER BY revenue DESC) AS revenue_rank
  FROM yearly_product
)
SELECT sales_year, product_name, revenue, revenue_rank FROM ranked
WHERE revenue_rank <= 5
ORDER BY sales_year, revenue_rank, product_key;

\echo 'Q5 [BQ5] - WINDOW: How does cumulative monthly revenue develop each year?'
-- Add one month at a time and restart the running total each January.
WITH monthly AS (
  SELECT d.sales_year, d.month_number, SUM(f.net_revenue) AS monthly_revenue
  FROM fact_sales f JOIN dim_date d USING (date_key)
  GROUP BY d.sales_year, d.month_number
)
SELECT sales_year, month_number, monthly_revenue,
       SUM(monthly_revenue) OVER year_to_date AS cumulative_revenue
FROM monthly
WINDOW year_to_date AS (
    PARTITION BY sales_year ORDER BY month_number
    ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
ORDER BY sales_year, month_number;

\echo 'Q6 [BQ6] - Period comparison: How does January-May revenue compare with the previous year?'
-- The last year ends in May, so compare January through May in every year.
WITH comparable AS (
  SELECT d.sales_year, SUM(f.net_revenue) AS revenue
  FROM fact_sales f JOIN dim_date d USING (date_key)
  WHERE d.month_number BETWEEN 1 AND 5
  GROUP BY d.sales_year
)
SELECT c.sales_year, c.revenue, p.revenue AS previous_year_revenue,
       ROUND(100.0 * (c.revenue - p.revenue) /
             NULLIF(p.revenue, 0), 2) AS yoy_growth_pct
FROM comparable c
LEFT JOIN comparable p ON p.sales_year = c.sales_year - 1
ORDER BY c.sales_year;

\echo 'Q7 [BQ2] - Which stock groups generate the most allocated revenue and profit?'
-- Weight each line before summing to avoid counting the same sale twice.
SELECT CASE WHEN GROUPING(g.stock_group_key) = 1 THEN 'Grand total'
            ELSE g.stock_group_name END AS stock_group,
       ROUND(SUM(f.net_revenue * b.allocation_weight), 2) AS allocated_revenue,
       ROUND(SUM(f.gross_profit * b.allocation_weight), 2) AS allocated_profit
FROM fact_sales f
JOIN bridge_product_stock_group b USING (product_key)
JOIN dim_stock_group g USING (stock_group_key)
GROUP BY GROUPING SETS ((g.stock_group_key, g.stock_group_name), ())
ORDER BY GROUPING(g.stock_group_key), allocated_revenue DESC, stock_group;
COMMIT;
