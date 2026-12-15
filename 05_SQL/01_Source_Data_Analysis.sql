/*
==========================================================
PROJECT: Enterprise 360
COURSE: Data Management and Business Intelligence
TASK: Task 1 - Domain Analysis and Description
STEP: 7 - Source Data Analysis
DATABASE: wideworldimporters

PURPOSE:
1. Understand source database architecture.
2. Explore schemas, tables and columns.
3. Identify primary and foreign key relationships.
4. Understand business processes and data availability.
5. Support conceptual and logical warehouse design.
==========================================================
*/

-- Query 1: Identify the current database and PostgreSQL version.

SELECT
    current_database() AS database_name,
    current_user AS username,
    version() AS postgres_version;


-- Query 2: List user-defined schemas.
/*  'information_schema', 'pg_catalog', and 'pg_toast' are built-in system schemas that PostgreSQL 
creates automatically in every database to manage its own internal metadata and storage. */

SELECT
    schema_name
FROM information_schema.schemata
WHERE schema_name NOT IN (
    'information_schema',
    'pg_catalog',
    'pg_toast'
)
ORDER BY schema_name;


-- Query 3: Count operational tables by schema.

SELECT
    table_schema AS schema_name,
    COUNT(*) AS number_of_tables
FROM information_schema.tables
WHERE table_type = 'BASE TABLE'
    AND table_schema IN (
        'application',
        'sales',
        'purchasing',
        'warehouse'
    )
GROUP BY table_schema
ORDER BY table_schema;


-- Query 4: Classify source tables.

/* A BASE TABLE is a permanent, physical table (CREATE TABLE) that stores actual rows of data on 
disk—as opposed to a VIEW (a saved virtual query), foreign table, or temporary table.*/

SELECT
    table_schema,
    table_name,
    CASE
        WHEN RIGHT(table_name, 8) = '_archive'
            THEN 'Archive Table'
        ELSE 'Current Table'
    END AS table_category
FROM information_schema.tables
WHERE table_type = 'BASE TABLE'
    AND table_schema IN (
        'application',
        'sales',
        'purchasing',
        'warehouse'
    )
ORDER BY table_schema, table_name;


-- Query 5: Explore sequences in the source database.

SELECT
    sequence_schema,
    sequence_name,
    data_type,
    start_value,
    increment
FROM information_schema.sequences
WHERE sequence_schema = 'sequences'
ORDER BY sequence_name;


-- Query 6: Explore the structure of the customers table.

SELECT
    ordinal_position,
    column_name,
    data_type,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE table_schema = 'sales'
    AND table_name = 'customers'
ORDER BY ordinal_position;


-- Query 7: Identify the primary key of sales.customers.

SELECT
    tc.table_schema,
    tc.table_name,
    tc.constraint_name,
    kcu.column_name,
    tc.constraint_type
FROM information_schema.table_constraints AS tc
JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_catalog = kcu.constraint_catalog
    AND tc.constraint_schema = kcu.constraint_schema
    AND tc.constraint_name = kcu.constraint_name
    AND tc.table_name = kcu.table_name
WHERE tc.table_schema = 'sales'
    AND tc.table_name = 'customers'
    AND tc.constraint_type = 'PRIMARY KEY';


-- Query 8: Count foreign key constraints.

SELECT
    table_schema AS schema_name,
    COUNT(*) AS foreign_key_count
FROM information_schema.table_constraints
WHERE constraint_type = 'FOREIGN KEY'
    AND table_schema IN (
        'application',
        'sales',
        'purchasing',
        'warehouse'
    )
GROUP BY table_schema
ORDER BY table_schema;

-- Query 9: Explore indexes on sales.customers.

SELECT
    schemaname,
    tablename,
    indexname,
    indexdef
FROM pg_indexes
WHERE schemaname = 'sales'
    AND tablename = 'customers'
ORDER BY indexname;

-- Query 10: Explore existing business views.

SELECT
    table_schema,
    table_name,
    view_definition
FROM information_schema.views
WHERE table_schema = 'website'
ORDER BY table_name;


-- Query 11: Identify the 22 selected source tables.

SELECT
    table_schema,
    table_name
FROM information_schema.tables
WHERE table_type = 'BASE TABLE'
AND (
    (table_schema = 'sales'
        AND table_name IN (
            'invoices',
            'invoicelines',
            'customers',
            'customercategories',
            'buyinggroups'
        ))
    OR
    (table_schema = 'purchasing'
        AND table_name IN (
            'purchaseorders',
            'purchaseorderlines',
            'suppliers',
            'suppliercategories'
        ))
    OR
    (table_schema = 'warehouse'
        AND table_name IN (
            'stockitemtransactions',
            'stockitems',
            'stockitemholdings',
            'stockgroups',
            'stockitemstockgroups',
            'packagetypes',
            'colors'
        ))
    OR
    (table_schema = 'application'
        AND table_name IN (
            'people',
            'cities',
            'stateprovinces',
            'countries',
            'transactiontypes',
            'deliverymethods'
        ))
)
ORDER BY table_schema, table_name;

-- Query 12: Explore column-level metadata.

SELECT
    table_schema,
    table_name,
    ordinal_position,
    column_name,
    data_type,
    character_maximum_length,
    numeric_precision,
    numeric_scale,
    is_nullable,
    column_default
FROM information_schema.columns
WHERE (table_schema, table_name) IN (
    ('sales', 'invoices'),
    ('sales', 'invoicelines'),
    ('sales', 'customers'),
    ('sales', 'customercategories'),
    ('sales', 'buyinggroups'),

    ('purchasing', 'purchaseorders'),
    ('purchasing', 'purchaseorderlines'),
    ('purchasing', 'suppliers'),
    ('purchasing', 'suppliercategories'),

    ('warehouse', 'stockitemtransactions'),
    ('warehouse', 'stockitems'),
    ('warehouse', 'stockitemholdings'),
    ('warehouse', 'stockgroups'),
    ('warehouse', 'stockitemstockgroups'),
    ('warehouse', 'packagetypes'),
    ('warehouse', 'colors'),

    ('application', 'people'),
    ('application', 'cities'),
    ('application', 'stateprovinces'),
    ('application', 'countries'),
    ('application', 'transactiontypes'),
    ('application', 'deliverymethods')
)
ORDER BY
    table_schema,
    table_name,
    ordinal_position;


-- Query 13: Explore sales invoice headers.

SELECT *
FROM sales.invoices
ORDER BY invoiceid
LIMIT 5;

-- Query 14: Explore sales invoice lines.

SELECT *
FROM sales.invoicelines
ORDER BY invoicelineid
LIMIT 5;

-- Query 15: Explore purchase order headers.

SELECT *
FROM purchasing.purchaseorders
ORDER BY purchaseorderid
LIMIT 5;

-- Query 16: Explore purchase order line items.

SELECT *
FROM purchasing.purchaseorderlines
ORDER BY purchaseorderlineid
LIMIT 5;

-- Query 17: Explore inventory movements.

SELECT *
FROM warehouse.stockitemtransactions
ORDER BY stockitemtransactionid
LIMIT 5;

-- Query 18: Explore product master data.

SELECT *
FROM warehouse.stockitems
ORDER BY stockitemid
LIMIT 5;

-- Query 19: Explore current inventory holdings.

SELECT *
FROM warehouse.stockitemholdings
ORDER BY stockitemid
LIMIT 5;


-- Query 20A: Explore customers.

SELECT *
FROM sales.customers
ORDER BY customerid
LIMIT 5;


-- Query 20B: Explore suppliers.

SELECT *
FROM purchasing.suppliers
ORDER BY supplierid
LIMIT 5;


-- Query 20C: Explore people.

SELECT *
FROM application.people
ORDER BY personid
LIMIT 5;


-- Query 21: Compare the structure of the three main
-- transaction tables.

SELECT
    table_schema,
    table_name,
    COUNT(*) AS number_of_columns
FROM information_schema.columns
WHERE (table_schema, table_name) IN (
    ('sales', 'invoicelines'),
    ('purchasing', 'purchaseorderlines'),
    ('warehouse', 'stockitemtransactions')
)
GROUP BY
    table_schema,
    table_name
ORDER BY
    table_schema,
    table_name;

-- Query 22: Identify primary keys in the source database.

SELECT
    tc.table_schema,
    tc.table_name,
    kcu.column_name AS primary_key,
    kcu.ordinal_position
FROM information_schema.table_constraints AS tc
INNER JOIN information_schema.key_column_usage AS kcu
    ON tc.constraint_catalog = kcu.constraint_catalog
    AND tc.constraint_schema = kcu.constraint_schema
    AND tc.constraint_name = kcu.constraint_name
    AND tc.table_name = kcu.table_name
WHERE tc.constraint_type = 'PRIMARY KEY'
    AND tc.table_schema IN (
        'application',
        'sales',
        'warehouse'
    )
ORDER BY
    tc.table_schema,
    tc.table_name,
    kcu.ordinal_position;


-- Query 23: Identify foreign key relationships.

SELECT
    ns.nspname AS source_schema,
    src.relname AS source_table,
    c.conname AS constraint_name,
    nt.nspname AS referenced_schema,
    tgt.relname AS referenced_table,
    pg_get_constraintdef(c.oid)
        AS relationship_definition
FROM pg_constraint AS c
INNER JOIN pg_class AS src
    ON c.conrelid = src.oid
INNER JOIN pg_namespace AS ns
    ON src.relnamespace = ns.oid
INNER JOIN pg_class AS tgt
    ON c.confrelid = tgt.oid
INNER JOIN pg_namespace AS nt
    ON tgt.relnamespace = nt.oid
WHERE c.contype = 'f'
    AND ns.nspname IN (
        'application',
        'sales',
        'warehouse'
    )
ORDER BY
    source_schema,
    source_table,
    constraint_name;

-- Query 24: Join invoices with customer information.

SELECT
    i.invoiceid,
    i.invoicedate,
    c.customerid,
    c.customername
FROM sales.invoices AS i
INNER JOIN sales.customers AS c
    ON i.customerid = c.customerid
ORDER BY i.invoiceid
LIMIT 10;


-- Query 25: Integrate sales transaction and master data.

SELECT
    il.invoicelineid,
    i.invoiceid,
    i.invoicedate,
    c.customername,
    si.stockitemname,
    il.quantity,
    il.unitprice,
    il.lineprofit
FROM sales.invoicelines AS il

INNER JOIN sales.invoices AS i
    ON il.invoiceid = i.invoiceid

INNER JOIN sales.customers AS c
    ON i.customerid = c.customerid

INNER JOIN warehouse.stockitems AS si
    ON il.stockitemid = si.stockitemid

ORDER BY il.invoicelineid
LIMIT 10;

-- Query 26: Analyze optional buying group relationships.

SELECT
    c.customerid,
    c.customername,
    c.buyinggroupid,
    bg.buyinggroupname
FROM sales.customers AS c
LEFT JOIN sales.buyinggroups AS bg
    ON c.buyinggroupid = bg.buyinggroupid
ORDER BY c.customerid
LIMIT 20;

-- Query 26B: Count customers with and without buying groups.

SELECT
    COUNT(*) AS total_customers,
    COUNT(buyinggroupid) AS with_buying_group,
    COUNT(*) - COUNT(buyinggroupid)
        AS without_buying_group
FROM sales.customers;

-- Query 27: Identify many-to-many product relationships.

SELECT
    si.stockitemid,
    si.stockitemname,
    COUNT(DISTINCT sg.stockgroupid) AS number_of_groups
FROM warehouse.stockitems AS si

INNER JOIN warehouse.stockitemstockgroups AS sisg
    ON si.stockitemid = sisg.stockitemid

INNER JOIN warehouse.stockgroups AS sg
    ON sisg.stockgroupid = sg.stockgroupid

GROUP BY
    si.stockitemid,
    si.stockitemname

HAVING COUNT(DISTINCT sg.stockgroupid) > 1

ORDER BY
    number_of_groups DESC,
    si.stockitemid;

-- Query 27B: Display stock groups associated
-- with each product.

SELECT
    si.stockitemid,
    si.stockitemname,
    COUNT(DISTINCT sg.stockgroupid) AS number_of_groups,
    STRING_AGG(
        DISTINCT sg.stockgroupname,
        ', ' ORDER BY sg.stockgroupname
    ) AS stock_groups
FROM warehouse.stockitems AS si

INNER JOIN warehouse.stockitemstockgroups AS sisg
    ON si.stockitemid = sisg.stockitemid

INNER JOIN warehouse.stockgroups AS sg
    ON sisg.stockgroupid = sg.stockgroupid

GROUP BY
    si.stockitemid,
    si.stockitemname

ORDER BY
    number_of_groups DESC,
    si.stockitemid;

-- Query 28: Analyze recursive billing relationships.

SELECT
    c.customerid,
    c.customername,
    c.billtocustomerid,
    b.customername AS billing_customer_name

FROM sales.customers AS c

INNER JOIN sales.customers AS b
    ON c.billtocustomerid = b.customerid

WHERE c.customerid <> c.billtocustomerid

ORDER BY c.customerid

LIMIT 20;


-- Query 28B: Count customer billing relationships.

SELECT
    COUNT(*) AS total_customers,

    COUNT(*) FILTER (
        WHERE customerid = billtocustomerid
    ) AS self_billing_customers,

    COUNT(*) FILTER (
        WHERE customerid <> billtocustomerid
    ) AS different_billing_customers,

    COUNT(*) FILTER (
        WHERE billtocustomerid IS NULL
    ) AS missing_billing_customers

FROM sales.customers;


-- Query 29: Explore the customer delivery geography.

SELECT
    c.customerid,
    c.customername,
    ci.cityname,
    sp.stateprovincename,
    co.countryname

FROM sales.customers AS c

INNER JOIN application.cities AS ci
    ON c.deliverycityid = ci.cityid

INNER JOIN application.stateprovinces AS sp
    ON ci.stateprovinceid = sp.stateprovinceid

INNER JOIN application.countries AS co
    ON sp.countryid = co.countryid

ORDER BY c.customerid

LIMIT 20;


-- Query 29B: Compare delivery and postal cities.

SELECT
    c.customerid,
    c.customername,
    dc.cityname AS delivery_city,
    pc.cityname AS postal_city

FROM sales.customers AS c

INNER JOIN application.cities AS dc
    ON c.deliverycityid = dc.cityid

INNER JOIN application.cities AS pc
    ON c.postalcityid = pc.cityid

ORDER BY c.customerid

LIMIT 20;


-- Query 30: Validate sales join cardinalities.

SELECT
    (SELECT COUNT(*)
     FROM sales.invoicelines) AS source_rows,

    COUNT(*) AS joined_rows,

    COUNT(DISTINCT il.invoicelineid)
        AS unique_invoice_lines

FROM sales.invoicelines AS il

INNER JOIN sales.invoices AS i
    ON il.invoiceid = i.invoiceid

INNER JOIN sales.customers AS c
    ON i.customerid = c.customerid

INNER JOIN warehouse.stockitems AS si
    ON il.stockitemid = si.stockitemid

INNER JOIN application.people AS p
    ON i.salespersonpersonid = p.personid

INNER JOIN warehouse.packagetypes AS pt
    ON il.packagetypeid = pt.packagetypeid;

-- Query 30B: Automatically validate sales grain.

WITH sales_validation AS (

    SELECT
        (SELECT COUNT(*)
         FROM sales.invoicelines) AS source_rows,

        COUNT(*) AS joined_rows,

        COUNT(DISTINCT il.invoicelineid)
            AS unique_invoice_lines

    FROM sales.invoicelines AS il

    INNER JOIN sales.invoices AS i
        ON il.invoiceid = i.invoiceid

    INNER JOIN sales.customers AS c
        ON i.customerid = c.customerid

    INNER JOIN warehouse.stockitems AS si
        ON il.stockitemid = si.stockitemid

    INNER JOIN application.people AS p
        ON i.salespersonpersonid = p.personid

    INNER JOIN warehouse.packagetypes AS pt
        ON il.packagetypeid = pt.packagetypeid
)

SELECT
    source_rows,
    joined_rows,
    unique_invoice_lines,

    CASE
        WHEN source_rows = joined_rows
         AND source_rows = unique_invoice_lines
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM sales_validation;


-- Query 31: Generate the source data dictionary.

SELECT
    table_schema,
    table_name,
    ordinal_position,
    column_name,
    data_type,
    character_maximum_length,
    numeric_precision,
    numeric_scale,
    is_nullable,
    column_default

FROM information_schema.columns

WHERE (table_schema, table_name) IN (
    ('sales', 'invoices'),
    ('sales', 'invoicelines'),
    ('sales', 'customers'),
    ('sales', 'customercategories'),
    ('sales', 'buyinggroups'),

    ('warehouse', 'stockitems'),
    ('warehouse', 'stockgroups'),
    ('warehouse', 'stockitemstockgroups'),
    ('warehouse', 'packagetypes'),
    ('warehouse', 'colors'),

    ('application', 'people'),
    ('application', 'cities'),
    ('application', 'stateprovinces'),
    ('application', 'countries'),
    ('application', 'deliverymethods')
)

ORDER BY
    table_schema,
    table_name,
    ordinal_position;



-- Query 32: Document source primary keys.

SELECT
    ns.nspname AS schema_name,
    t.relname AS table_name,
    c.conname AS constraint_name,
    pg_get_constraintdef(c.oid)
        AS primary_key_definition

FROM pg_constraint AS c

INNER JOIN pg_class AS t
    ON c.conrelid = t.oid

INNER JOIN pg_namespace AS ns
    ON t.relnamespace = ns.oid

WHERE c.contype = 'p'
    AND ns.nspname IN (
        'application',
        'sales',
        'warehouse'
    )

ORDER BY
    schema_name,
    table_name;

-- Query 33: Document source foreign key relationships.

SELECT
    ns.nspname AS source_schema,
    src.relname AS source_table,
    nt.nspname AS referenced_schema,
    tgt.relname AS referenced_table,
    c.conname AS constraint_name,
    pg_get_constraintdef(c.oid)
        AS foreign_key_definition,
    c.convalidated AS is_validated

FROM pg_constraint AS c

INNER JOIN pg_class AS src
    ON c.conrelid = src.oid

INNER JOIN pg_namespace AS ns
    ON src.relnamespace = ns.oid

INNER JOIN pg_class AS tgt
    ON c.confrelid = tgt.oid

INNER JOIN pg_namespace AS nt
    ON tgt.relnamespace = nt.oid

WHERE c.contype = 'f'
    AND ns.nspname IN (
        'application',
        'sales',
        'warehouse'
    )

ORDER BY
    source_schema,
    source_table,
    constraint_name;


-- Query 34: Generate source table inventory.

SELECT
    schemaname AS schema_name,
    relname AS table_name,
    n_live_tup AS estimated_records,

    CASE
        WHEN (schemaname, relname) IN (
            ('sales', 'invoices'),
            ('sales', 'invoicelines'),
            ('sales', 'customers'),
            ('sales', 'customercategories'),
            ('sales', 'buyinggroups'),

            ('warehouse', 'stockitems'),
            ('warehouse', 'stockgroups'),
            ('warehouse', 'stockitemstockgroups'),
            ('warehouse', 'packagetypes'),
            ('warehouse', 'colors'),

            ('application', 'people'),
            ('application', 'cities'),
            ('application', 'stateprovinces'),
            ('application', 'countries')
        )
        THEN 'SELECTED'

        WHEN schemaname = 'application'
         AND relname = 'deliverymethods'
        THEN 'OPTIONAL'

        WHEN RIGHT(relname, 8) = '_archive'
        THEN 'ARCHIVE'

        ELSE 'NOT SELECTED'

    END AS project_usage

FROM pg_stat_user_tables

WHERE schemaname IN (
    'application',
    'sales',
    'purchasing',
    'warehouse'
)

ORDER BY
    schema_name,
    table_name;

-- Query 35: Analyze sales data coverage.

SELECT
    MIN(i.invoicedate) AS earliest_invoice_date,
    MAX(i.invoicedate) AS latest_invoice_date,

    COUNT(DISTINCT i.invoiceid) AS total_invoices,

    COUNT(il.invoicelineid) AS total_invoice_lines,

    COUNT(DISTINCT i.customerid) AS unique_customers,

    COUNT(DISTINCT il.stockitemid) AS unique_products,

    COUNT(DISTINCT i.salespersonpersonid)
        AS unique_salespersons

FROM sales.invoices AS i

INNER JOIN sales.invoicelines AS il
    ON i.invoiceid = il.invoiceid;


-- Query 36: Validate sales transaction data quality.

SELECT
    COUNT(*) AS total_records,

    COUNT(*) FILTER (
        WHERE quantity IS NULL
    ) AS missing_quantity,

    COUNT(*) FILTER (
        WHERE unitprice IS NULL
    ) AS missing_unit_price,

    COUNT(*) FILTER (
        WHERE lineprofit IS NULL
    ) AS missing_profit,

    COUNT(*) FILTER (
        WHERE extendedprice IS NULL
    ) AS missing_extended_price,

    COUNT(*) FILTER (
        WHERE taxamount IS NULL
    ) AS missing_tax_amount,

    COUNT(*) FILTER (
        WHERE quantity = 0
    ) AS zero_quantity,

    COUNT(*) FILTER (
        WHERE quantity < 0
    ) AS negative_quantity,

    COUNT(*) FILTER (
        WHERE unitprice < 0
    ) AS negative_unit_price,

    COUNT(*) FILTER (
        WHERE lineprofit < 0
    ) AS negative_profit,

    COUNT(*) - COUNT(DISTINCT invoicelineid)
        AS duplicate_or_missing_invoice_line_ids

FROM sales.invoicelines;


-- Query 36B: Analyze invoices and credit notes.

SELECT
    i.iscreditnote,

    COUNT(DISTINCT i.invoiceid)
        AS number_of_invoices,

    COUNT(il.invoicelineid)
        AS number_of_invoice_lines,

    SUM(il.quantity) AS total_quantity,

    SUM(il.extendedprice) AS extended_amount,

    SUM(il.lineprofit) AS total_profit

FROM sales.invoices AS i

INNER JOIN sales.invoicelines AS il
    ON i.invoiceid = il.invoiceid

GROUP BY i.iscreditnote

ORDER BY i.iscreditnote;


-- Query 37: Compare alternative revenue calculations.

SELECT
    invoicelineid,
    quantity,
    unitprice,
    taxrate,
    taxamount,
    extendedprice,

    quantity * unitprice
        AS calculated_net_revenue,

    extendedprice - taxamount
        AS source_net_revenue,

    (extendedprice - taxamount)
        - (quantity * unitprice)
        AS revenue_difference

FROM sales.invoicelines

ORDER BY invoicelineid

LIMIT 20;

-- Query 37B: Validate revenue consistency across all rows.

SELECT
    COUNT(*) AS total_invoice_lines,

    COUNT(*) FILTER (
        WHERE extendedprice IS NOT NULL
          AND taxamount IS NOT NULL
          AND quantity IS NOT NULL
          AND unitprice IS NOT NULL
    ) AS comparable_rows,

    COUNT(*) FILTER (
        WHERE ABS(
            (extendedprice - taxamount)
            - (quantity * unitprice)
        ) <= 0.01
    ) AS matching_records,

    COUNT(*) FILTER (
        WHERE ABS(
            (extendedprice - taxamount)
            - (quantity * unitprice)
        ) > 0.01
    ) AS mismatching_records,

    MAX(
        ABS(
            (extendedprice - taxamount)
            - (quantity * unitprice)
        )
    ) AS maximum_difference

FROM sales.invoicelines;


-- Query 38: Calculate overall sales performance.

SELECT
    COUNT(DISTINCT invoiceid)
        AS total_invoices,

    COUNT(*) AS total_invoice_lines,

    SUM(quantity)
        AS total_quantity,

    ROUND(
        SUM(extendedprice - taxamount)::NUMERIC, 2
    ) AS total_net_revenue,

    ROUND(
        SUM(taxamount)::NUMERIC, 2
    ) AS total_tax,

    ROUND(
        SUM(lineprofit)::NUMERIC, 2
    ) AS total_gross_profit,

    ROUND(
        100.0 * SUM(lineprofit)::NUMERIC
        / NULLIF(SUM(extendedprice - taxamount)::NUMERIC, 0),
        2
    ) AS gross_profit_margin_percentage,

    ROUND(
        SUM(extendedprice - taxamount)::NUMERIC
        / NULLIF(COUNT(DISTINCT invoiceid), 0),
        2
    ) AS average_invoice_value

FROM sales.invoicelines;

-- Query 39: Analyze annual sales performance.

SELECT
    EXTRACT(YEAR FROM i.invoicedate)::INTEGER
        AS sales_year,

    COUNT(DISTINCT i.invoiceid)
        AS total_invoices,

    COUNT(il.invoicelineid)
        AS total_invoice_lines,

    SUM(il.quantity)
        AS total_quantity,

    SUM(il.extendedprice - il.taxamount)
        AS net_revenue,

    SUM(il.lineprofit)
        AS gross_profit,

    ROUND(
        100.0 * SUM(il.lineprofit)
        / NULLIF(
            SUM(il.extendedprice - il.taxamount), 0
        ),
        2
    ) AS profit_margin_percentage

FROM sales.invoicelines AS il

INNER JOIN sales.invoices AS i
    ON il.invoiceid = i.invoiceid

GROUP BY
    EXTRACT(YEAR FROM i.invoicedate)

ORDER BY
    sales_year;


-- Query 40: Analyze monthly sales performance.

SELECT
    DATE_TRUNC('month', i.invoicedate)::DATE
        AS sales_month,

    EXTRACT(YEAR FROM i.invoicedate)::INTEGER
        AS sales_year,

    EXTRACT(MONTH FROM i.invoicedate)::INTEGER
        AS month_number,

    TO_CHAR(i.invoicedate, 'FMMonth')
        AS month_name,

    COUNT(DISTINCT i.invoiceid)
        AS total_invoices,

    SUM(il.quantity)
        AS total_quantity,

    SUM(il.extendedprice - il.taxamount)
        AS net_revenue,

    SUM(il.lineprofit)
        AS gross_profit,

    ROUND(
        100.0 * SUM(il.lineprofit)
        / NULLIF(
            SUM(il.extendedprice - il.taxamount), 0
        ),
        2
    ) AS profit_margin_percentage

FROM sales.invoicelines AS il

INNER JOIN sales.invoices AS i
    ON il.invoiceid = i.invoiceid

GROUP BY
    DATE_TRUNC('month', i.invoicedate)::DATE,
    EXTRACT(YEAR FROM i.invoicedate),
    EXTRACT(MONTH FROM i.invoicedate),
    TO_CHAR(i.invoicedate, 'FMMonth')

ORDER BY
    sales_month;


-- Query 41: Analyze product sales performance.

SELECT
    si.stockitemid,

    si.stockitemname,

    COUNT(DISTINCT il.invoiceid)
        AS total_invoices,

    COUNT(il.invoicelineid)
        AS total_invoice_lines,

    SUM(il.quantity)
        AS total_quantity,

    SUM(il.extendedprice - il.taxamount)
        AS net_revenue,

    SUM(il.lineprofit)
        AS gross_profit,

    ROUND(
        100.0 * SUM(il.lineprofit)
        / NULLIF(
            SUM(il.extendedprice - il.taxamount), 0
        ),
        2
    ) AS profit_margin_percentage

FROM sales.invoicelines AS il

INNER JOIN warehouse.stockitems AS si
    ON il.stockitemid = si.stockitemid

GROUP BY
    si.stockitemid,
    si.stockitemname

ORDER BY
    net_revenue DESC,
    si.stockitemid;


-- Query 41B: Identify top 10 profitable products.

SELECT
    si.stockitemid,

    si.stockitemname,

    SUM(il.quantity)
        AS total_quantity,

    SUM(il.extendedprice - il.taxamount)
        AS net_revenue,

    SUM(il.lineprofit)
        AS gross_profit,

    ROUND(
        100.0 * SUM(il.lineprofit)
        / NULLIF(
            SUM(il.extendedprice - il.taxamount), 0
        ),
        2
    ) AS profit_margin_percentage

FROM sales.invoicelines AS il

INNER JOIN warehouse.stockitems AS si
    ON il.stockitemid = si.stockitemid

GROUP BY
    si.stockitemid,
    si.stockitemname

ORDER BY
    gross_profit DESC,
    si.stockitemid

LIMIT 10;


-- Query 41C: Investigate negative-profit products.

SELECT
    si.stockitemid,

    si.stockitemname,

    COUNT(*) AS loss_making_invoice_lines,

    SUM(il.quantity)
        AS quantity_on_loss_making_lines,

    SUM(il.extendedprice - il.taxamount)
        AS revenue_on_loss_making_lines,

    SUM(il.lineprofit)
        AS total_negative_profit

FROM sales.invoicelines AS il

INNER JOIN warehouse.stockitems AS si
    ON il.stockitemid = si.stockitemid

WHERE il.lineprofit < 0

GROUP BY
    si.stockitemid,
    si.stockitemname

ORDER BY
    total_negative_profit ASC,
    si.stockitemid

LIMIT 10;


-- Query 42: Analyze customer sales performance.

SELECT
    c.customerid,

    c.customername,

    COUNT(DISTINCT i.invoiceid)
        AS total_invoices,

    COUNT(il.invoicelineid)
        AS total_invoice_lines,

    SUM(il.quantity)
        AS total_quantity,

    SUM(il.extendedprice - il.taxamount)
        AS net_revenue,

    SUM(il.lineprofit)
        AS gross_profit,

    ROUND(
        100.0 * SUM(il.lineprofit)
        / NULLIF(
            SUM(il.extendedprice - il.taxamount), 0
        ),
        2
    ) AS profit_margin_percentage,

    ROUND(
        SUM(il.extendedprice - il.taxamount)
        / NULLIF(COUNT(DISTINCT i.invoiceid), 0),
        2
    ) AS average_invoice_value

FROM sales.invoicelines AS il

INNER JOIN sales.invoices AS i
    ON il.invoiceid = i.invoiceid

INNER JOIN sales.customers AS c
    ON i.customerid = c.customerid

GROUP BY
    c.customerid,
    c.customername

ORDER BY
    net_revenue DESC,
    c.customerid;

-- Query 42B: Analyze billing customer performance.

SELECT
    b.customerid AS billing_customer_id,

    b.customername AS billing_customer_name,

    COUNT(DISTINCT i.customerid)
        AS unique_purchasing_customers,

    COUNT(DISTINCT i.invoiceid)
        AS total_invoices,

    SUM(il.quantity)
        AS total_quantity,

    SUM(il.extendedprice - il.taxamount)
        AS net_revenue,

    SUM(il.lineprofit)
        AS gross_profit,

    ROUND(
        100.0 * SUM(il.lineprofit)
        / NULLIF(
            SUM(il.extendedprice - il.taxamount), 0
        ),
        2
    ) AS profit_margin_percentage

FROM sales.invoicelines AS il

INNER JOIN sales.invoices AS i
    ON il.invoiceid = i.invoiceid

INNER JOIN sales.customers AS b
    ON i.billtocustomerid = b.customerid

GROUP BY
    b.customerid,
    b.customername

ORDER BY
    net_revenue DESC,
    b.customerid;


-- Query 42C: Reconcile revenue across dimensions.

WITH source_total AS (

    SELECT
        SUM(extendedprice - taxamount)
            AS net_revenue
    FROM sales.invoicelines

),

product_totals AS (

    SELECT
        si.stockitemid,

        SUM(il.extendedprice - il.taxamount)
            AS net_revenue

    FROM sales.invoicelines AS il

    INNER JOIN warehouse.stockitems AS si
        ON il.stockitemid = si.stockitemid

    GROUP BY si.stockitemid

),

customer_totals AS (

    SELECT
        c.customerid,

        SUM(il.extendedprice - il.taxamount)
            AS net_revenue

    FROM sales.invoicelines AS il

    INNER JOIN sales.invoices AS i
        ON il.invoiceid = i.invoiceid

    INNER JOIN sales.customers AS c
        ON i.customerid = c.customerid

    GROUP BY c.customerid

)

SELECT
    s.net_revenue AS source_revenue,

    p.net_revenue AS product_revenue,

    c.net_revenue AS customer_revenue,

    CASE
        WHEN s.net_revenue = p.net_revenue
         AND s.net_revenue = c.net_revenue
        THEN 'PASS'
        ELSE 'FAIL'
    END AS validation_status

FROM source_total AS s

CROSS JOIN (
    SELECT SUM(net_revenue) AS net_revenue
    FROM product_totals
) AS p

CROSS JOIN (
    SELECT SUM(net_revenue) AS net_revenue
    FROM customer_totals
) AS c;


-- Query 43: Analyze salesperson performance.

SELECT
    p.personid AS salesperson_id,

    p.fullname AS salesperson_name,

    COUNT(DISTINCT i.invoiceid)
        AS total_invoices,

    COUNT(DISTINCT i.customerid)
        AS unique_customers,

    SUM(il.quantity)
        AS total_quantity,

    SUM(il.extendedprice - il.taxamount)
        AS net_revenue,

    SUM(il.lineprofit)
        AS gross_profit,

    ROUND(
        100.0 * SUM(il.lineprofit)
        / NULLIF(
            SUM(il.extendedprice - il.taxamount), 0
        ),
        2
    ) AS profit_margin_percentage

FROM sales.invoicelines AS il

INNER JOIN sales.invoices AS i
    ON il.invoiceid = i.invoiceid

INNER JOIN application.people AS p
    ON i.salespersonpersonid = p.personid

GROUP BY
    p.personid,
    p.fullname

ORDER BY
    net_revenue DESC,
    p.personid;


-- Query 44: Analyze customer category performance.

SELECT
    cc.customercategoryid,

    cc.customercategoryname,

    COUNT(DISTINCT c.customerid)
        AS total_customers,

    COUNT(DISTINCT i.invoiceid)
        AS total_invoices,

    SUM(il.quantity)
        AS total_quantity,

    SUM(il.extendedprice - il.taxamount)
        AS net_revenue,

    SUM(il.lineprofit)
        AS gross_profit,

    ROUND(
        100.0 * SUM(il.lineprofit)
        / NULLIF(
            SUM(il.extendedprice - il.taxamount), 0
        ),
        2
    ) AS profit_margin_percentage

FROM sales.invoicelines AS il

INNER JOIN sales.invoices AS i
    ON il.invoiceid = i.invoiceid

INNER JOIN sales.customers AS c
    ON i.customerid = c.customerid

INNER JOIN sales.customercategories AS cc
    ON c.customercategoryid = cc.customercategoryid

GROUP BY
    cc.customercategoryid,
    cc.customercategoryname

ORDER BY
    net_revenue DESC,
    cc.customercategoryid;


-- Query 44B: Analyze buying group performance.

SELECT
    bg.buyinggroupid,

    COALESCE(
        bg.buyinggroupname,
        'No Buying Group'
    ) AS buying_group_name,

    COUNT(DISTINCT c.customerid)
        AS total_customers,

    COUNT(DISTINCT i.invoiceid)
        AS total_invoices,

    SUM(il.extendedprice - il.taxamount)
        AS net_revenue,

    SUM(il.lineprofit)
        AS gross_profit,

    ROUND(
        100.0 * SUM(il.lineprofit)
        / NULLIF(
            SUM(il.extendedprice - il.taxamount), 0
        ),
        2
    ) AS profit_margin_percentage

FROM sales.invoicelines AS il

INNER JOIN sales.invoices AS i
    ON il.invoiceid = i.invoiceid

INNER JOIN sales.customers AS c
    ON i.customerid = c.customerid

LEFT JOIN sales.buyinggroups AS bg
    ON c.buyinggroupid = bg.buyinggroupid

GROUP BY
    bg.buyinggroupid,
    bg.buyinggroupname

ORDER BY
    net_revenue DESC;


-- Query 45: Demonstrate stock group double counting.

SELECT
    sg.stockgroupid,

    sg.stockgroupname,

    COUNT(DISTINCT il.invoicelineid)
        AS total_invoice_lines,

    SUM(il.extendedprice - il.taxamount)
        AS unallocated_revenue,

    SUM(il.lineprofit)
        AS unallocated_profit

FROM sales.invoicelines AS il

INNER JOIN warehouse.stockitemstockgroups AS sisg
    ON il.stockitemid = sisg.stockitemid

INNER JOIN warehouse.stockgroups AS sg
    ON sisg.stockgroupid = sg.stockgroupid

GROUP BY
    sg.stockgroupid,
    sg.stockgroupname

ORDER BY
    unallocated_revenue DESC;


-- Query 45A: Quantify revenue inflation.

WITH original_sales AS (

    SELECT
        COUNT(*) AS original_rows,

        SUM(extendedprice - taxamount)
            AS original_revenue

    FROM sales.invoicelines

),

joined_sales AS (

    SELECT
        COUNT(*) AS joined_rows,

        SUM(il.extendedprice - il.taxamount)
            AS joined_revenue

    FROM sales.invoicelines AS il

    INNER JOIN warehouse.stockitemstockgroups AS sisg
        ON il.stockitemid = sisg.stockitemid

)

SELECT
    o.original_rows,

    j.joined_rows,

    j.joined_rows - o.original_rows
        AS additional_rows,

    o.original_revenue,

    j.joined_revenue,

    j.joined_revenue - o.original_revenue
        AS revenue_overstatement,

    ROUND(
        100.0 *
        (j.joined_revenue - o.original_revenue)
        / NULLIF(o.original_revenue, 0),
        2
    ) AS inflation_percentage

FROM original_sales AS o

CROSS JOIN joined_sales AS j;


-- Query 45B: Calculate product stock group weights.

WITH product_group_mapping AS (

    SELECT DISTINCT
        stockitemid,
        stockgroupid

    FROM warehouse.stockitemstockgroups

),

group_counts AS (

    SELECT
        stockitemid,

        COUNT(*) AS number_of_groups

    FROM product_group_mapping

    GROUP BY stockitemid

)

SELECT
    pg.stockitemid,

    si.stockitemname,

    pg.stockgroupid,

    sg.stockgroupname,

    gc.number_of_groups,

    1.0 / gc.number_of_groups
        AS allocation_weight

FROM product_group_mapping AS pg

INNER JOIN group_counts AS gc
    ON pg.stockitemid = gc.stockitemid

INNER JOIN warehouse.stockitems AS si
    ON pg.stockitemid = si.stockitemid

INNER JOIN warehouse.stockgroups AS sg
    ON pg.stockgroupid = sg.stockgroupid

ORDER BY
    pg.stockitemid,
    pg.stockgroupid;


-- Query 45C: Calculate allocated stock group performance.

WITH product_group_mapping AS (

    SELECT DISTINCT
        stockitemid,
        stockgroupid

    FROM warehouse.stockitemstockgroups

),

group_counts AS (

    SELECT
        stockitemid,

        COUNT(*) AS number_of_groups

    FROM product_group_mapping

    GROUP BY stockitemid

),

weighted_bridge AS (

    SELECT
        pg.stockitemid,

        pg.stockgroupid,

        1.0 / gc.number_of_groups
            AS allocation_weight

    FROM product_group_mapping AS pg

    INNER JOIN group_counts AS gc
        ON pg.stockitemid = gc.stockitemid

)

SELECT
    sg.stockgroupid,

    sg.stockgroupname,

    ROUND(
        SUM(
            il.quantity * wb.allocation_weight
        ), 2
    ) AS allocated_quantity,

    ROUND(
        SUM(
            (il.extendedprice - il.taxamount)
            * wb.allocation_weight
        ), 2
    ) AS allocated_revenue,

    ROUND(
        SUM(
            il.lineprofit * wb.allocation_weight
        ), 2
    ) AS allocated_profit,

    ROUND(
        100.0 *
        SUM(il.lineprofit * wb.allocation_weight)
        / NULLIF(
            SUM(
                (il.extendedprice - il.taxamount)
                * wb.allocation_weight
            ), 0
        ),
        2
    ) AS profit_margin_percentage

FROM sales.invoicelines AS il

INNER JOIN weighted_bridge AS wb
    ON il.stockitemid = wb.stockitemid

INNER JOIN warehouse.stockgroups AS sg
    ON wb.stockgroupid = sg.stockgroupid

GROUP BY
    sg.stockgroupid,
    sg.stockgroupname

ORDER BY
    allocated_revenue DESC;


-- Query 45D: Validate weighted allocation.

WITH product_group_mapping AS (

    SELECT DISTINCT
        stockitemid,
        stockgroupid

    FROM warehouse.stockitemstockgroups

),

weighted_bridge AS (

    SELECT
        stockitemid,

        stockgroupid,

        1.0 / COUNT(*) OVER (
            PARTITION BY stockitemid
        ) AS allocation_weight

    FROM product_group_mapping

),

source_totals AS (

    SELECT
        SUM(extendedprice - taxamount)
            AS source_revenue,

        SUM(lineprofit)
            AS source_profit

    FROM sales.invoicelines

),

allocated_totals AS (

    SELECT
        SUM(
            (il.extendedprice - il.taxamount)
            * wb.allocation_weight
        ) AS allocated_revenue,

        SUM(
            il.lineprofit * wb.allocation_weight
        ) AS allocated_profit,

        COUNT(DISTINCT il.invoicelineid)
            AS covered_invoice_lines

    FROM sales.invoicelines AS il

    INNER JOIN weighted_bridge AS wb
        ON il.stockitemid = wb.stockitemid

)

SELECT
    s.source_revenue,

    ROUND(a.allocated_revenue, 2)
        AS allocated_revenue,

    s.source_profit,

    ROUND(a.allocated_profit, 2)
        AS allocated_profit,

    a.covered_invoice_lines,

    CASE
        WHEN ABS(
            s.source_revenue - a.allocated_revenue
        ) <= 0.01

        AND ABS(
            s.source_profit - a.allocated_profit
        ) <= 0.01

        AND a.covered_invoice_lines = (
            SELECT COUNT(*)
            FROM sales.invoicelines
        )

        THEN 'PASS'
        ELSE 'FAIL'

    END AS validation_status

FROM source_totals AS s

CROSS JOIN allocated_totals AS a;


-- Query 46: Compare January-May year-over-year sales.

WITH comparable_sales AS (

    SELECT
        EXTRACT(YEAR FROM i.invoicedate)::INTEGER
            AS sales_year,

        COUNT(DISTINCT i.invoiceid)
            AS total_invoices,

        SUM(il.extendedprice - il.taxamount)
            AS net_revenue,

        SUM(il.lineprofit)
            AS gross_profit

    FROM sales.invoicelines AS il

    INNER JOIN sales.invoices AS i
        ON il.invoiceid = i.invoiceid

    WHERE EXTRACT(MONTH FROM i.invoicedate)
        BETWEEN 1 AND 5

    GROUP BY
        EXTRACT(YEAR FROM i.invoicedate)

),

previous_year_sales AS (

    SELECT
        sales_year,

        total_invoices,

        net_revenue,

        gross_profit,

        LAG(net_revenue) OVER (
            ORDER BY sales_year
        ) AS previous_year_revenue,

        LAG(gross_profit) OVER (
            ORDER BY sales_year
        ) AS previous_year_profit

    FROM comparable_sales

)

SELECT
    sales_year,

    total_invoices,

    net_revenue,

    previous_year_revenue,

    ROUND(
        100.0 *
        (net_revenue - previous_year_revenue)
        / NULLIF(previous_year_revenue, 0),
        2
    ) AS revenue_growth_percentage,

    gross_profit,

    previous_year_profit,

    ROUND(
        100.0 *
        (gross_profit - previous_year_profit)
        / NULLIF(previous_year_profit, 0),
        2
    ) AS profit_growth_percentage

FROM previous_year_sales

ORDER BY sales_year;