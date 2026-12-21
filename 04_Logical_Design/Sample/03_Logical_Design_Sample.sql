-- Task 3 | Run on enterprise_360 after the warehouse load.
-- Three complete WWI invoices. All queries share one consistent snapshot.
BEGIN TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY;
SET LOCAL search_path TO dw, pg_catalog;

-- One result per physical table, with all original columns.
SELECT * FROM dim_date
WHERE date_key IN (SELECT date_key FROM fact_sales WHERE invoice_id IN (39151, 61364, 66907))
ORDER BY date_key;

-- Include both roles so each fact key can be traced to its customer.
SELECT * FROM dim_customer
WHERE customer_key IN (
    SELECT customer_key FROM fact_sales WHERE invoice_id IN (39151, 61364, 66907)
    UNION
    SELECT billing_customer_key FROM fact_sales WHERE invoice_id IN (39151, 61364, 66907)
)
ORDER BY customer_key;

SELECT * FROM dim_salesperson
WHERE salesperson_key IN (SELECT salesperson_key FROM fact_sales WHERE invoice_id IN (39151, 61364, 66907))
ORDER BY salesperson_key;

SELECT * FROM dim_package_type
WHERE package_type_key IN (SELECT package_type_key FROM fact_sales WHERE invoice_id IN (39151, 61364, 66907))
ORDER BY package_type_key;

SELECT * FROM dim_product
WHERE product_key IN (SELECT product_key FROM fact_sales WHERE invoice_id IN (39151, 61364, 66907))
ORDER BY product_key;

SELECT * FROM dim_stock_group
WHERE stock_group_key IN (
    SELECT stock_group_key FROM bridge_product_stock_group
    WHERE product_key IN (SELECT product_key FROM fact_sales WHERE invoice_id IN (39151, 61364, 66907))
)
ORDER BY stock_group_key;

SELECT * FROM bridge_product_stock_group
WHERE product_key IN (SELECT product_key FROM fact_sales WHERE invoice_id IN (39151, 61364, 66907))
ORDER BY product_key, stock_group_key;

SELECT * FROM fact_sales
WHERE invoice_id IN (39151, 61364, 66907)
ORDER BY invoice_line_id;

-- BQ1 | Group only the three sample invoices by calendar month.
SELECT d.sales_year, d.month_number,
       SUM(f.net_revenue) AS revenue, SUM(f.gross_profit) AS profit
FROM fact_sales f JOIN dim_date d USING (date_key)
WHERE f.invoice_id IN (39151, 61364, 66907)
GROUP BY d.sales_year, d.month_number
ORDER BY d.sales_year, d.month_number;

-- BQ2 | Split the sample by membership weight before rounding totals.
SELECT g.stock_group_name,
       ROUND(SUM(f.net_revenue * b.allocation_weight), 2) AS allocated_revenue,
       ROUND(SUM(f.gross_profit * b.allocation_weight), 2) AS allocated_profit
FROM fact_sales f
JOIN bridge_product_stock_group b USING (product_key)
JOIN dim_stock_group g USING (stock_group_key)
WHERE f.invoice_id IN (39151, 61364, 66907)
GROUP BY g.stock_group_key, g.stock_group_name
ORDER BY allocated_revenue DESC, g.stock_group_name;

COMMIT;
