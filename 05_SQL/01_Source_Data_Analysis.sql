-- Enterprise 360 | Task 1: invoiced sales and profitability
-- Run in wideworldimporters. Each query is independent and read-only.
-- The CSV exporter uses the numbered headings for queries 2 and 3.

-- Query 1: How many base tables and views are in each WWI schema?
SELECT table_schema,
       count(*) FILTER (WHERE table_type = 'BASE TABLE') AS base_tables,
       count(*) FILTER (WHERE table_type = 'VIEW') AS views
FROM information_schema.tables
WHERE table_schema IN ('application','sales','warehouse','purchasing','website')
GROUP BY table_schema
ORDER BY table_schema;

-- Query 2: Which tables feed 04_Extract_Source.sql?
SELECT * FROM (VALUES
    ('application', 'cities'),
    ('application', 'countries'),
    ('application', 'people'),
    ('application', 'stateprovinces'),
    ('sales', 'buyinggroups'),
    ('sales', 'customercategories'),
    ('sales', 'customers'),
    ('sales', 'invoicelines'),
    ('sales', 'invoices'),
    ('warehouse', 'colors'),
    ('warehouse', 'packagetypes'),
    ('warehouse', 'stockgroups'),
    ('warehouse', 'stockitems'),
    ('warehouse', 'stockitemstockgroups')
) AS selected(schema_name, table_name);

-- Query 3: Three-column dictionary for the 14 ETL tables.
-- Set etl_only to FALSE to include unused columns from these same tables.
WITH settings AS (SELECT TRUE AS etl_only),
source_fields (source_table, fields) AS (
    VALUES
        ('application.cities'::regclass,
         ARRAY['cityid','cityname','stateprovinceid']),
        ('application.countries'::regclass,
         ARRAY['countryid','countryname']),
        ('application.people'::regclass,
         ARRAY['personid','fullname']),
        ('application.stateprovinces'::regclass,
         ARRAY['stateprovinceid','stateprovincename','countryid']),
        ('sales.buyinggroups'::regclass,
         ARRAY['buyinggroupid','buyinggroupname']),
        ('sales.customercategories'::regclass,
         ARRAY['customercategoryid','customercategoryname']),
        ('sales.customers'::regclass,
         ARRAY['customerid','customername','customercategoryid','buyinggroupid','deliverycityid']),
        ('sales.invoicelines'::regclass,
         ARRAY['invoicelineid','invoiceid','stockitemid','packagetypeid','quantity','taxamount','lineprofit','extendedprice']),
        ('sales.invoices'::regclass,
         ARRAY['invoiceid','customerid','billtocustomerid','salespersonpersonid','invoicedate']),
        ('warehouse.colors'::regclass,
         ARRAY['colorid','colorname']),
        ('warehouse.packagetypes'::regclass,
         ARRAY['packagetypeid','packagetypename']),
        ('warehouse.stockgroups'::regclass,
         ARRAY['stockgroupid','stockgroupname']),
        ('warehouse.stockitems'::regclass,
         ARRAY['stockitemid','stockitemname','colorid','brand','size']),
        ('warehouse.stockitemstockgroups'::regclass,
         ARRAY['stockitemid','stockgroupid'])
)
SELECT n.nspname || '.' || c.relname AS "Table name",
       a.attname AS "Column name",
       format_type(a.atttypid, a.atttypmod)
       || CASE WHEN bool_or(k.contype = 'p') THEN ' (PK)' ELSE '' END
       || CASE WHEN bool_or(k.contype = 'f') THEN ' (FK)' ELSE '' END
       AS "Data type and key"
FROM source_fields s
JOIN pg_class c ON c.oid = s.source_table
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid
LEFT JOIN pg_constraint k ON k.conrelid = c.oid
    AND k.contype IN ('p', 'f') AND a.attnum = ANY(k.conkey)
CROSS JOIN settings
WHERE a.attnum > 0 AND NOT a.attisdropped
  AND (NOT etl_only OR a.attname::text = ANY(s.fields))
GROUP BY n.nspname, c.relname, a.attnum, a.attname, a.atttypid, a.atttypmod
ORDER BY n.nspname, c.relname, a.attnum;

-- Query 4: Exact row counts for the selected tables.
SELECT 'application.cities' AS source_table, count(*) AS records FROM application.cities
UNION ALL
SELECT 'application.countries' AS source_table, count(*) AS records FROM application.countries
UNION ALL
SELECT 'application.people' AS source_table, count(*) AS records FROM application.people
UNION ALL
SELECT 'application.stateprovinces' AS source_table, count(*) AS records FROM application.stateprovinces
UNION ALL
SELECT 'sales.buyinggroups' AS source_table, count(*) AS records FROM sales.buyinggroups
UNION ALL
SELECT 'sales.customercategories' AS source_table, count(*) AS records FROM sales.customercategories
UNION ALL
SELECT 'sales.customers' AS source_table, count(*) AS records FROM sales.customers
UNION ALL
SELECT 'sales.invoicelines' AS source_table, count(*) AS records FROM sales.invoicelines
UNION ALL
SELECT 'sales.invoices' AS source_table, count(*) AS records FROM sales.invoices
UNION ALL
SELECT 'warehouse.colors' AS source_table, count(*) AS records FROM warehouse.colors
UNION ALL
SELECT 'warehouse.packagetypes' AS source_table, count(*) AS records FROM warehouse.packagetypes
UNION ALL
SELECT 'warehouse.stockgroups' AS source_table, count(*) AS records FROM warehouse.stockgroups
UNION ALL
SELECT 'warehouse.stockitems' AS source_table, count(*) AS records FROM warehouse.stockitems
UNION ALL
SELECT 'warehouse.stockitemstockgroups' AS source_table, count(*) AS records FROM warehouse.stockitemstockgroups
ORDER BY source_table;

-- Query 5: Which periods are complete? Compare 2016 only through May.
SELECT extract(year FROM invoicedate) AS sales_year,
       min(invoicedate) AS first_invoice, max(invoicedate) AS last_invoice,
       count(DISTINCT extract(month FROM invoicedate)) AS months_with_sales
FROM sales.invoices
GROUP BY sales_year
ORDER BY sales_year;

-- Query 6: One warehouse fact per invoice line.
SELECT (SELECT count(*) FROM sales.invoices) AS invoice_headers,
       count(DISTINCT invoiceid) AS invoices_with_lines,
       count(*) AS invoice_lines,
       count(DISTINCT invoicelineid) AS distinct_line_ids
FROM sales.invoicelines;

-- Query 7: Which customers and products appear in invoiced sales?
SELECT count(DISTINCT c.customerid) AS purchasing_customers,
       count(DISTINCT c.customercategoryid) AS customer_categories,
       count(DISTINCT s.stockitemid) AS products_sold,
       count(DISTINCT i.salespersonpersonid) AS salespeople,
       count(DISTINCT l.packagetypeid) AS package_types
FROM sales.invoices i
JOIN sales.invoicelines l USING (invoiceid)
JOIN sales.customers c ON c.customerid = i.customerid
JOIN warehouse.stockitems s USING (stockitemid);

-- Query 8: Check missing values and price arithmetic. Losses are retained.
SELECT count(*) FILTER (WHERE quantity IS NULL OR unitprice IS NULL
                       OR extendedprice IS NULL OR taxamount IS NULL
                       OR lineprofit IS NULL) AS incomplete_lines,
       count(*) FILTER (WHERE quantity <= 0 OR unitprice < 0) AS invalid_inputs,
       count(*) FILTER (WHERE lineprofit < 0) AS loss_lines,
       max(abs(quantity * unitprice - (extendedprice - taxamount))) AS max_price_difference,
       (SELECT count(*) FROM sales.customers WHERE buyinggroupid IS NULL)
           AS customers_without_optional_group
FROM sales.invoicelines;

-- Query 9: Check the grain and required references before inner joins can hide gaps.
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

-- Query 10: Multiple memberships require a weighted product-to-group bridge.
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

-- Query 11: How often do the purchasing and billing customers differ?
SELECT count(DISTINCT customerid) AS purchasers,
       count(DISTINCT billtocustomerid) AS billing_customers,
       count(*) FILTER (WHERE customerid = billtocustomerid) AS same_customer_invoices,
       count(*) FILTER (WHERE customerid <> billtocustomerid) AS different_customer_invoices
FROM sales.invoices;

-- Query 12: Baseline for warehouse reconciliation. Exclude tax from revenue.
SELECT sum(quantity) AS quantity,
       sum(extendedprice - taxamount) AS net_revenue,
       sum(taxamount) AS tax,
       sum(lineprofit) AS gross_profit,
       round(100.0 * sum(lineprofit) /
             nullif(sum(extendedprice - taxamount), 0), 2) AS margin_pct
FROM sales.invoicelines;
