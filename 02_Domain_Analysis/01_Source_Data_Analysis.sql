-- Enterprise 360 | Task 1 | Source data profiling
-- Run in wideworldimporters. The table inventory, keys, row counts and ETL
-- selection are exported separately by 02_Data_Dictionary.sql.

-- Q1 - How many base tables and views are in each source schema?
SELECT table_schema,
       count(*) FILTER (WHERE table_type = 'BASE TABLE') AS base_tables,
       count(*) FILTER (WHERE table_type = 'VIEW') AS views
FROM information_schema.tables
WHERE table_schema IN ('application','sales','warehouse','purchasing','website')
GROUP BY table_schema
ORDER BY table_schema;

-- Q2 - What date range and how many months of sales does each year cover?
-- The final year covers January through May only.
SELECT extract(year FROM invoicedate) AS sales_year,
       min(invoicedate) AS first_invoice, max(invoicedate) AS last_invoice,
       count(DISTINCT extract(month FROM invoicedate)) AS months_with_sales
FROM sales.invoices
GROUP BY sales_year
ORDER BY sales_year;

-- Q3 - How many invoices and distinct invoice lines are there?
SELECT (SELECT count(*) FROM sales.invoices) AS invoice_headers,
       count(DISTINCT invoiceid) AS invoices_with_lines,
       count(*) AS invoice_lines,
       count(DISTINCT invoicelineid) AS distinct_line_ids
FROM sales.invoicelines;

-- Q4 - How many customers, categories, products, salespersons and package types appear in sales?
-- Count purchasing customers here. Q8 compares both customer roles.
SELECT count(DISTINCT c.customerid) AS purchasing_customers,
       count(DISTINCT c.customercategoryid) AS customer_categories,
       count(DISTINCT s.stockitemid) AS products_sold,
       count(DISTINCT i.salespersonpersonid) AS salespeople,
       count(DISTINCT l.packagetypeid) AS package_types
FROM sales.invoices i
JOIN sales.invoicelines l USING (invoiceid)
JOIN sales.customers c ON c.customerid = i.customerid
JOIN warehouse.stockitems s USING (stockitemid);

-- Q5 - Are financial inputs complete, and how many lines have a loss?
SELECT count(*) FILTER (WHERE quantity IS NULL OR unitprice IS NULL
                       OR extendedprice IS NULL OR taxamount IS NULL
                       OR lineprofit IS NULL) AS incomplete_lines,
       count(*) FILTER (WHERE quantity <= 0 OR unitprice < 0) AS invalid_inputs,
       count(*) FILTER (WHERE lineprofit < 0) AS loss_lines,
       max(abs(quantity * unitprice - (extendedprice - taxamount))) AS max_price_difference,
       (SELECT count(*) FROM sales.customers WHERE buyinggroupid IS NULL)
           AS customers_without_optional_group
FROM sales.invoicelines;

-- Q6 - Are invoice line IDs unique and required references present?
SELECT count(*) - count(DISTINCT l.invoicelineid) AS duplicate_line_ids,
       count(*) FILTER (WHERE i.invoiceid IS NULL) AS missing_invoice,
       count(*) FILTER (WHERE c.customerid IS NULL) AS missing_customer,
       count(*) FILTER (WHERE b.customerid IS NULL) AS missing_billing_customer,
       count(*) FILTER (WHERE p.personid IS NULL) AS missing_salesperson,
       count(*) FILTER (WHERE s.stockitemid IS NULL) AS missing_product,
       count(*) FILTER (WHERE t.packagetypeid IS NULL) AS missing_package
FROM sales.invoicelines l
LEFT JOIN sales.invoices i USING (invoiceid)
LEFT JOIN sales.customers c ON c.customerid = i.customerid
LEFT JOIN sales.customers b ON b.customerid = i.billtocustomerid
LEFT JOIN application.people p ON p.personid = i.salespersonpersonid
LEFT JOIN warehouse.stockitems s ON s.stockitemid = l.stockitemid
LEFT JOIN warehouse.packagetypes t ON t.packagetypeid = l.packagetypeid;

-- Q7 - How many products belong to zero, one or multiple stock groups?
-- Products in multiple groups require weighted allocation.
WITH memberships AS (
    SELECT s.stockitemid, count(DISTINCT g.stockgroupid) AS groups_per_product
    FROM warehouse.stockitems s
    LEFT JOIN warehouse.stockitemstockgroups g USING (stockitemid)
    GROUP BY s.stockitemid
)
SELECT count(*) FILTER (WHERE groups_per_product = 0) AS unclassified,
       count(*) FILTER (WHERE groups_per_product = 1) AS one_group,
       count(*) FILTER (WHERE groups_per_product > 1) AS multiple_groups,
       sum(groups_per_product) AS distinct_memberships
FROM memberships;

-- Q8 - How often do the purchasing and billing customers differ?
SELECT count(DISTINCT customerid) AS purchasers,
       count(DISTINCT billtocustomerid) AS billing_customers,
       count(*) FILTER (WHERE customerid = billtocustomerid) AS same_customer_invoices,
       count(*) FILTER (WHERE customerid <> billtocustomerid) AS different_customer_invoices
FROM sales.invoices;

-- Q9 - What are the source totals for warehouse reconciliation?
-- Net revenue excludes tax. Keep loss lines in the profit total.
SELECT sum(quantity) AS quantity,
       sum(extendedprice - taxamount) AS net_revenue,
       sum(taxamount) AS tax,
       sum(lineprofit) AS gross_profit,
       round(100.0 * sum(lineprofit) /
             nullif(sum(extendedprice - taxamount), 0), 2) AS margin_pct
FROM sales.invoicelines;
