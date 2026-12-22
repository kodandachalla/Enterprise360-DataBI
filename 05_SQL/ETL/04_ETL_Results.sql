-- Shared by the full ETL and the read-only warehouse report.
\echo
\echo 'Warehouse row counts'
SELECT 'dim_date' AS table_name, count(*) AS records FROM dw.dim_date UNION ALL
SELECT 'dim_product', count(*) FROM dw.dim_product UNION ALL
SELECT 'dim_customer', count(*) FROM dw.dim_customer UNION ALL
SELECT 'dim_salesperson', count(*) FROM dw.dim_salesperson UNION ALL
SELECT 'dim_package_type', count(*) FROM dw.dim_package_type UNION ALL
SELECT 'dim_stock_group', count(*) FROM dw.dim_stock_group UNION ALL
SELECT 'bridge_product_stock_group', count(*) FROM dw.bridge_product_stock_group UNION ALL
SELECT 'fact_sales', count(*) FROM dw.fact_sales;

\echo 'Sales totals'
SELECT count(DISTINCT invoice_id) AS invoices, sum(quantity) AS quantity,
       sum(net_revenue) AS net_revenue, sum(tax_amount) AS tax,
       sum(gross_profit) AS gross_profit
FROM dw.fact_sales;

\echo 'Stock group allocation check (expected differences are zero)'
WITH weights AS (
    SELECT p.product_key, coalesce(sum(b.allocation_weight), 0) AS total_weight
    FROM dw.dim_product p
    LEFT JOIN dw.bridge_product_stock_group b USING (product_key)
    GROUP BY p.product_key
)
SELECT (SELECT count(*) FROM weights WHERE abs(total_weight - 1) > 0.00000000001)
           AS products_with_invalid_weights,
       round(sum(f.net_revenue * (w.total_weight - 1)), 2) AS revenue_difference,
       round(sum(f.gross_profit * (w.total_weight - 1)), 2) AS profit_difference
FROM dw.fact_sales f JOIN weights w USING (product_key);
