-- Enterprise 360 | Task 1: invoiced sales and profitability
-- Run in wideworldimporters. Each query is independent and read-only.
-- 01_run_source.sh saves each query to the CSV named below its heading.
-- 02_run_data_dictionary.sh reuses queries 2 and 3 by number.

-- Query 1: How many base tables and views are in each WWI schema?
-- CSV: 01_Schema_Table_and_View_Counts.csv
SELECT table_schema,
       count(*) FILTER (WHERE table_type = 'BASE TABLE') AS base_tables,
       count(*) FILTER (WHERE table_type = 'VIEW') AS views
FROM information_schema.tables
WHERE table_schema IN ('application','sales','warehouse','purchasing','website')
GROUP BY table_schema
ORDER BY table_schema;

-- Query 2: Inventory of all 48 base tables, including archives and empty tables.
-- CSV: 02_48_Source_Tables_ETL_Status.csv
-- The 14 selected tables supply 04_Extract_Source.sql. Website contains views.
WITH selected(schema_name, table_name) AS (VALUES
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
)
SELECT t.table_schema AS schema_name, t.table_name,
       count(*) AS column_count,
       CASE WHEN s.table_name IS NOT NULL THEN 'SELECTED'
            WHEN right(t.table_name, 8) = '_archive' THEN 'ARCHIVE'
            ELSE 'NOT SELECTED' END AS project_usage
FROM information_schema.tables t
JOIN information_schema.columns c USING (table_schema, table_name)
LEFT JOIN selected s ON s.schema_name = t.table_schema AND s.table_name = t.table_name
WHERE t.table_type = 'BASE TABLE'
  AND t.table_schema IN ('application','sales','purchasing','warehouse')
GROUP BY t.table_schema, t.table_name, s.table_name
ORDER BY t.table_schema, t.table_name;

-- Query 3: Every source column, its type, key, reference and use in the ETL.
-- CSV: 03_557_Columns_Types_and_Keys.csv
-- Start with the catalog, then flag the 45 fields used by the extract.
WITH source_fields (source_table, fields) AS (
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
), column_keys AS (
    -- Match each FK column to the target at the same position, including composite keys.
    SELECT k.conrelid, col.source_num,
           concat_ws('/', CASE WHEN bool_or(k.contype = 'p') THEN 'PK' END,
                          CASE WHEN bool_or(k.contype = 'f') THEN 'FK' END) AS key_type,
           string_agg(k.confrelid::regclass || '.' || ref.attname, ', ' ORDER BY k.conname)
               AS referenced_column
    FROM pg_constraint k
    CROSS JOIN LATERAL unnest(k.conkey, k.confkey) AS col(source_num, target_num)
    LEFT JOIN pg_attribute ref ON ref.attrelid = k.confrelid AND ref.attnum = col.target_num
    WHERE k.contype IN ('p','f')
    GROUP BY k.conrelid, col.source_num
)
SELECT n.nspname AS table_schema, c.relname AS table_name,
       a.attnum AS ordinal_position, a.attname AS column_name,
       format_type(a.atttypid, a.atttypmod) AS formatted_type,
       CASE WHEN a.attnotnull THEN 'NO' ELSE 'YES' END AS is_nullable,
       k.key_type, k.referenced_column,
       coalesce(a.attname::text = ANY(s.fields), false) AS used_in_etl
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid
LEFT JOIN source_fields s ON s.source_table = c.oid
LEFT JOIN column_keys k ON k.conrelid = c.oid AND k.source_num = a.attnum
WHERE c.relkind IN ('r','p') AND a.attnum > 0 AND NOT a.attisdropped
  AND n.nspname IN ('application','sales','purchasing','warehouse')
ORDER BY n.nspname, c.relname, a.attnum;

-- Query 4: Exact row counts for the selected tables.
-- CSV: 04_14_Selected_Tables_Row_Counts.csv
SELECT 'application.cities' AS source_table, count(*) AS records FROM application.cities
UNION ALL
SELECT 'application.countries', count(*) FROM application.countries
UNION ALL
SELECT 'application.people', count(*) FROM application.people
UNION ALL
SELECT 'application.stateprovinces', count(*) FROM application.stateprovinces
UNION ALL
SELECT 'sales.buyinggroups', count(*) FROM sales.buyinggroups
UNION ALL
SELECT 'sales.customercategories', count(*) FROM sales.customercategories
UNION ALL
SELECT 'sales.customers', count(*) FROM sales.customers
UNION ALL
SELECT 'sales.invoicelines', count(*) FROM sales.invoicelines
UNION ALL
SELECT 'sales.invoices', count(*) FROM sales.invoices
UNION ALL
SELECT 'warehouse.colors', count(*) FROM warehouse.colors
UNION ALL
SELECT 'warehouse.packagetypes', count(*) FROM warehouse.packagetypes
UNION ALL
SELECT 'warehouse.stockgroups', count(*) FROM warehouse.stockgroups
UNION ALL
SELECT 'warehouse.stockitems', count(*) FROM warehouse.stockitems
UNION ALL
SELECT 'warehouse.stockitemstockgroups', count(*) FROM warehouse.stockitemstockgroups
ORDER BY source_table;

-- Query 5: Which periods are complete? Compare 2016 only through May.
-- CSV: 05_Invoice_Date_Coverage_by_Year.csv
SELECT extract(year FROM invoicedate) AS sales_year,
       min(invoicedate) AS first_invoice, max(invoicedate) AS last_invoice,
       count(DISTINCT extract(month FROM invoicedate)) AS months_with_sales
FROM sales.invoices
GROUP BY sales_year
ORDER BY sales_year;

-- Query 6: One warehouse fact per invoice line.
-- CSV: 06_Invoice_and_Line_Counts.csv
SELECT (SELECT count(*) FROM sales.invoices) AS invoice_headers,
       count(DISTINCT invoiceid) AS invoices_with_lines,
       count(*) AS invoice_lines,
       count(DISTINCT invoicelineid) AS distinct_line_ids
FROM sales.invoicelines;

-- Query 7: Which customers and products appear in invoiced sales?
-- CSV: 07_Customers_Products_and_Salespersons.csv
-- Count the purchaser here. Query 11 compares both customer roles.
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
-- CSV: 08_Financial_and_Missing_Value_Checks.csv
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
-- CSV: 09_Duplicate_Lines_and_Missing_References.csv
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
-- CSV: 10_Product_Stock_Group_Membership.csv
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
-- CSV: 11_Purchasing_and_Billing_Customers.csv
SELECT count(DISTINCT customerid) AS purchasers,
       count(DISTINCT billtocustomerid) AS billing_customers,
       count(*) FILTER (WHERE customerid = billtocustomerid) AS same_customer_invoices,
       count(*) FILTER (WHERE customerid <> billtocustomerid) AS different_customer_invoices
FROM sales.invoices;

-- Query 12: Baseline for warehouse reconciliation. Exclude tax from revenue.
-- CSV: 12_Sales_and_Profit_Totals.csv
SELECT sum(quantity) AS quantity,
       sum(extendedprice - taxamount) AS net_revenue,
       sum(taxamount) AS tax,
       sum(lineprofit) AS gross_profit,
       round(100.0 * sum(lineprofit) /
             nullif(sum(extendedprice - taxamount), 0), 2) AS margin_pct
FROM sales.invoicelines;
