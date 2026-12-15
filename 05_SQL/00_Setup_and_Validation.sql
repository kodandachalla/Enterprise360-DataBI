-- =====================================================================
-- ENTERPRISE 360 | Day 1: Source database preparation and validation
-- Academic year 2026/2027 | PostgreSQL 18 | 5 December 2026
-- Purpose: reproduce Steps 1-6, or verify an existing Day 1 installation.
-- Source: Microsoft WWI, PostgreSQL conversion from NVIDIA auto-ontology-eval.
-- https://github.com/NVIDIA/auto-ontology-eval/tree/main/datasets/wideworldimporters
-- Prerequisites: PostgreSQL, psql, original six DDL files and 48 CSV files.
-- Save as 05_SQL/00_Setup_and_Validation.sql.
-- Run from the project root (Enterprise_360_WWI) using Git Bash:
--   psql -X -h localhost -p 5432 -U postgres -d postgres -w -f 05_SQL/00_Setup_and_Validation.sql
-- Default: validation only (safe for the user's existing populated database).
-- For a NEW empty source database only, add -v setup=1 before -f.
-- Passwords are read by libpq from %APPDATA%/postgresql/pgpass.conf on Windows.
-- Use -w (never prompt), NOT -W (force password prompts on each connection).
-- For the observed partial installation (31 indexes, 0 views), use -v repair=1.
-- Repair requires original, unmodified 04_indexes.sql and 06_views.sql.
-- No password in this script, no DROP/TRUNCATE, no Python required.
-- This is a psql script, not a pgAdmin Query Tool script: it uses backslash commands.
-- Original DDL files are reused unchanged; keep their original license/notices.
-- =====================================================================
\set ON_ERROR_STOP on
\encoding UTF8
\pset pager off
\if :{?setup}
\else
    \set setup 0
\endif

\if :{?repair}
\else
    \set repair 0
\endif

-- The two write modes must not be used together.
SELECT (:setup)::boolean AND (:repair)::boolean AS invalid_modes \gset
\if :invalid_modes
    DO $$ BEGIN RAISE EXCEPTION 'Choose setup OR repair, not both'; END $$;
\endif

\if :setup
    \echo 'SETUP MODE: create missing databases and populate an empty source.'
    \connect postgres
    -- CREATE DATABASE cannot execute inside a transaction. Generate only missing databases.
    SELECT format('CREATE DATABASE %I', n)
    FROM (VALUES ('wideworldimporters'), ('enterprise_360')) AS d(n)
    WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = d.n)
    \gexec

    \connect enterprise_360
    -- Separate raw preparation, dimensional modeling and reporting layers.
    CREATE SCHEMA IF NOT EXISTS staging;
    CREATE SCHEMA IF NOT EXISTS dw;
    CREATE SCHEMA IF NOT EXISTS analytics;

    \connect wideworldimporters
    -- Refuse setup if business schemas already exist, to prevent duplicate imports.
    SELECT NOT EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN ('application','purchasing','sales','warehouse','website')
    ) AS source_is_empty \gset
    \if :source_is_empty
        \echo 'Empty source confirmed.'
    \else
        \echo 'Setup skipped: source schemas already exist. Run default validation mode instead.'
        DO $$ BEGIN RAISE EXCEPTION 'Source already exists: use validation or repair mode'; END $$;
    \endif

    -- DDL, CSV loading and relationships are one transaction. Any SQL error stops psql;
    -- disconnecting with an open transaction rolls it back. Databases created above remain.
    BEGIN;
    \echo 'Phase 1: create schemas, sequences, tables and indexes'
    \i '01_Data/Raw/wideworldimporters/ddl/01_schemas.sql'
    \i '01_Data/Raw/wideworldimporters/ddl/02_sequences.sql'
    \i '01_Data/Raw/wideworldimporters/ddl/03_tables.sql'
    \i '01_Data/Raw/wideworldimporters/ddl/04_indexes.sql'

    -- Phase 2: bulk load CSVs through the client, not the server filesystem.
    -- HEADER skips the first row; CSV column order must match the supplied DDL.
    -- Backslash-N represents SQL NULL, and UTF8 preserves non-ASCII text.
    \echo 'Phase 2: import 48 CSV files'
    \copy application.cities FROM '01_Data/Raw/wideworldimporters/data/Application.Cities.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.cities_archive FROM '01_Data/Raw/wideworldimporters/data/Application.Cities_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.countries FROM '01_Data/Raw/wideworldimporters/data/Application.Countries.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.countries_archive FROM '01_Data/Raw/wideworldimporters/data/Application.Countries_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.deliverymethods FROM '01_Data/Raw/wideworldimporters/data/Application.DeliveryMethods.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.deliverymethods_archive FROM '01_Data/Raw/wideworldimporters/data/Application.DeliveryMethods_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.paymentmethods FROM '01_Data/Raw/wideworldimporters/data/Application.PaymentMethods.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.paymentmethods_archive FROM '01_Data/Raw/wideworldimporters/data/Application.PaymentMethods_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.people FROM '01_Data/Raw/wideworldimporters/data/Application.People.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.people_archive FROM '01_Data/Raw/wideworldimporters/data/Application.People_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.stateprovinces FROM '01_Data/Raw/wideworldimporters/data/Application.StateProvinces.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.stateprovinces_archive FROM '01_Data/Raw/wideworldimporters/data/Application.StateProvinces_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.systemparameters FROM '01_Data/Raw/wideworldimporters/data/Application.SystemParameters.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.transactiontypes FROM '01_Data/Raw/wideworldimporters/data/Application.TransactionTypes.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy application.transactiontypes_archive FROM '01_Data/Raw/wideworldimporters/data/Application.TransactionTypes_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy purchasing.purchaseorderlines FROM '01_Data/Raw/wideworldimporters/data/Purchasing.PurchaseOrderLines.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy purchasing.purchaseorders FROM '01_Data/Raw/wideworldimporters/data/Purchasing.PurchaseOrders.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy purchasing.suppliercategories FROM '01_Data/Raw/wideworldimporters/data/Purchasing.SupplierCategories.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy purchasing.suppliercategories_archive FROM '01_Data/Raw/wideworldimporters/data/Purchasing.SupplierCategories_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy purchasing.suppliers FROM '01_Data/Raw/wideworldimporters/data/Purchasing.Suppliers.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy purchasing.suppliers_archive FROM '01_Data/Raw/wideworldimporters/data/Purchasing.Suppliers_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy purchasing.suppliertransactions FROM '01_Data/Raw/wideworldimporters/data/Purchasing.SupplierTransactions.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy sales.buyinggroups FROM '01_Data/Raw/wideworldimporters/data/Sales.BuyingGroups.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy sales.buyinggroups_archive FROM '01_Data/Raw/wideworldimporters/data/Sales.BuyingGroups_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy sales.customercategories FROM '01_Data/Raw/wideworldimporters/data/Sales.CustomerCategories.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy sales.customercategories_archive FROM '01_Data/Raw/wideworldimporters/data/Sales.CustomerCategories_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy sales.customers FROM '01_Data/Raw/wideworldimporters/data/Sales.Customers.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy sales.customers_archive FROM '01_Data/Raw/wideworldimporters/data/Sales.Customers_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy sales.customertransactions FROM '01_Data/Raw/wideworldimporters/data/Sales.CustomerTransactions.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy sales.invoicelines FROM '01_Data/Raw/wideworldimporters/data/Sales.InvoiceLines.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy sales.invoices FROM '01_Data/Raw/wideworldimporters/data/Sales.Invoices.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy sales.orderlines FROM '01_Data/Raw/wideworldimporters/data/Sales.OrderLines.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy sales.orders FROM '01_Data/Raw/wideworldimporters/data/Sales.Orders.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy sales.specialdeals FROM '01_Data/Raw/wideworldimporters/data/Sales.SpecialDeals.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.coldroomtemperatures FROM '01_Data/Raw/wideworldimporters/data/Warehouse.ColdRoomTemperatures.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.coldroomtemperatures_archive FROM '01_Data/Raw/wideworldimporters/data/Warehouse.ColdRoomTemperatures_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.colors FROM '01_Data/Raw/wideworldimporters/data/Warehouse.Colors.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.colors_archive FROM '01_Data/Raw/wideworldimporters/data/Warehouse.Colors_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.packagetypes FROM '01_Data/Raw/wideworldimporters/data/Warehouse.PackageTypes.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.packagetypes_archive FROM '01_Data/Raw/wideworldimporters/data/Warehouse.PackageTypes_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.stockgroups FROM '01_Data/Raw/wideworldimporters/data/Warehouse.StockGroups.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.stockgroups_archive FROM '01_Data/Raw/wideworldimporters/data/Warehouse.StockGroups_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.stockitemholdings FROM '01_Data/Raw/wideworldimporters/data/Warehouse.StockItemHoldings.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.stockitems FROM '01_Data/Raw/wideworldimporters/data/Warehouse.StockItems.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.stockitems_archive FROM '01_Data/Raw/wideworldimporters/data/Warehouse.StockItems_Archive.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.stockitemstockgroups FROM '01_Data/Raw/wideworldimporters/data/Warehouse.StockItemStockGroups.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.stockitemtransactions FROM '01_Data/Raw/wideworldimporters/data/Warehouse.StockItemTransactions.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');
    \copy warehouse.vehicletemperatures FROM '01_Data/Raw/wideworldimporters/data/Warehouse.VehicleTemperatures.csv' WITH (FORMAT CSV, HEADER TRUE, NULL '\N', ENCODING 'UTF8');

    \echo 'Phase 3: establish foreign keys and views'
    -- Load data first so inter-table foreign keys can be created afterward.
    \i '01_Data/Raw/wideworldimporters/ddl/05_fkeys.sql'
    \i '01_Data/Raw/wideworldimporters/ddl/06_views.sql'

-- Check structural counts per schema; an overwritten DDL file cannot silently pass.
DO $check_structure$
DECLARE
    r record;
    t bigint; i bigint; f bigint; v bigint;
BEGIN
    FOR r IN SELECT * FROM (VALUES
        ('application',15,24,12,0), ('purchasing',7,26,21,0),
        ('sales',12,52,45,0), ('warehouse',14,25,20,0), ('website',0,0,0,3)
    ) AS expected(schema_name,tables,indexes,fkeys,views)
    LOOP
        SELECT count(*) INTO t FROM information_schema.tables
            WHERE table_schema=r.schema_name AND table_type='BASE TABLE';
        SELECT count(*) INTO i FROM pg_indexes WHERE schemaname=r.schema_name;
        SELECT count(*) INTO f FROM information_schema.table_constraints
            WHERE table_schema=r.schema_name AND constraint_type='FOREIGN KEY';
        SELECT count(*) INTO v FROM information_schema.views WHERE table_schema=r.schema_name;
        IF (t,i,f,v) IS DISTINCT FROM (r.tables::bigint,r.indexes::bigint,r.fkeys::bigint,r.views::bigint) THEN
            RAISE EXCEPTION 'Structure mismatch in %: tables/indexes/FKs/views = %/%/%/%. Check original DDL files.',r.schema_name,t,i,f,v;
        END IF;
    END LOOP;
    IF EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace
        WHERE c.contype='f' AND NOT c.convalidated AND n.nspname IN ('application','purchasing','sales','warehouse')) THEN
        RAISE EXCEPTION 'Unvalidated foreign key found';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM sales.invoices HAVING count(*)=70510
        AND min(invoicedate)=DATE '2013-01-01' AND max(invoicedate)=DATE '2016-05-31') THEN
        RAISE EXCEPTION 'Invoice history does not match the baseline';
    END IF;
END $check_structure$;
-- Exact reconciliation against the 48 COPY counts observed in the successful import.
-- These are baseline counts for this dataset version, not a byte-for-byte CSV comparison.
DO $check_rows$
DECLARE
    r record;
    actual bigint;
BEGIN
    FOR r IN SELECT * FROM (VALUES
        ('application','cities',37940),
        ('application','cities_archive',28),
        ('application','countries',190),
        ('application','countries_archive',37),
        ('application','deliverymethods',10),
        ('application','deliverymethods_archive',1),
        ('application','paymentmethods',4),
        ('application','paymentmethods_archive',1),
        ('application','people',1111),
        ('application','people_archive',961),
        ('application','stateprovinces',53),
        ('application','stateprovinces_archive',104),
        ('application','systemparameters',1),
        ('application','transactiontypes',13),
        ('application','transactiontypes_archive',1),
        ('purchasing','purchaseorderlines',8367),
        ('purchasing','purchaseorders',2074),
        ('purchasing','suppliercategories',9),
        ('purchasing','suppliercategories_archive',1),
        ('purchasing','suppliers',13),
        ('purchasing','suppliers_archive',13),
        ('purchasing','suppliertransactions',2438),
        ('sales','buyinggroups',2),
        ('sales','buyinggroups_archive',0),
        ('sales','customercategories',8),
        ('sales','customercategories_archive',1),
        ('sales','customers',663),
        ('sales','customers_archive',51),
        ('sales','customertransactions',97147),
        ('sales','invoicelines',228265),
        ('sales','invoices',70510),
        ('sales','orderlines',231412),
        ('sales','orders',73595),
        ('sales','specialdeals',2),
        ('warehouse','coldroomtemperatures',4),
        ('warehouse','coldroomtemperatures_archive',1200000),
        ('warehouse','colors',36),
        ('warehouse','colors_archive',1),
        ('warehouse','packagetypes',14),
        ('warehouse','packagetypes_archive',0),
        ('warehouse','stockgroups',10),
        ('warehouse','stockgroups_archive',1),
        ('warehouse','stockitemholdings',227),
        ('warehouse','stockitems',227),
        ('warehouse','stockitems_archive',444),
        ('warehouse','stockitemstockgroups',442),
        ('warehouse','stockitemtransactions',236667),
        ('warehouse','vehicletemperatures',65998)
    ) AS expected(schema_name, table_name, row_count)
    LOOP
        EXECUTE format('SELECT count(*) FROM %I.%I', r.schema_name, r.table_name) INTO actual;
        IF actual <> r.row_count THEN
            RAISE EXCEPTION 'Row count mismatch for %.%: expected %, got %',
                r.schema_name, r.table_name, r.row_count, actual;
        END IF;
    END LOOP;
    RAISE NOTICE 'All 48 table counts match the observed import baseline.';
END $check_rows$;
    COMMIT;
\else
    \if :repair
    \else
        \echo 'VALIDATION MODE: no database creation or CSV re-import.'
    \endif
\endif


\if :repair
    \echo 'REPAIR MODE: preserve all existing data; restore missing indexes and views.'
    \connect wideworldimporters
    BEGIN;
    -- Recognize the observed partial build or already-complete objects only.
    WITH expected(schema_name,tables,base_indexes,full_indexes,fkeys) AS (VALUES
        ('application',15,8,24,12),('purchasing',7,5,26,21),
        ('sales',12,9,52,45),('warehouse',14,9,25,20)
    ), actual AS (
        SELECT e.*,
            (SELECT count(*) FROM information_schema.tables t WHERE t.table_schema=e.schema_name AND t.table_type='BASE TABLE') AS t,
            (SELECT count(*) FROM pg_indexes i WHERE i.schemaname=e.schema_name) AS i,
            (SELECT count(*) FROM information_schema.table_constraints c WHERE c.table_schema=e.schema_name AND c.constraint_type='FOREIGN KEY') AS f
        FROM expected e
    )
    SELECT bool_and(t=tables AND f=fkeys) AND (bool_and(i=base_indexes) OR bool_and(i=full_indexes)) AS repair_safe,
           bool_and(i=base_indexes) AS need_indexes FROM actual \gset
    SELECT count(*)=0 AS need_views, count(*) IN (0,3) AS views_safe
    FROM information_schema.views WHERE table_schema='website' \gset
    \if :repair_safe
    \else
        DO $$ BEGIN RAISE EXCEPTION 'Unexpected source structure; automatic repair refused'; END $$;
    \endif
    \if :views_safe
    \else
        DO $$ BEGIN RAISE EXCEPTION 'Unexpected partial website views; automatic repair refused'; END $$;
    \endif
    \if :need_indexes
        \i '01_Data/Raw/wideworldimporters/ddl/04_indexes.sql'
    \endif
    \if :need_views
        \i '01_Data/Raw/wideworldimporters/ddl/06_views.sql'
    \endif
-- Check structural counts per schema; an overwritten DDL file cannot silently pass.
DO $check_structure$
DECLARE
    r record;
    t bigint; i bigint; f bigint; v bigint;
BEGIN
    FOR r IN SELECT * FROM (VALUES
        ('application',15,24,12,0), ('purchasing',7,26,21,0),
        ('sales',12,52,45,0), ('warehouse',14,25,20,0), ('website',0,0,0,3)
    ) AS expected(schema_name,tables,indexes,fkeys,views)
    LOOP
        SELECT count(*) INTO t FROM information_schema.tables
            WHERE table_schema=r.schema_name AND table_type='BASE TABLE';
        SELECT count(*) INTO i FROM pg_indexes WHERE schemaname=r.schema_name;
        SELECT count(*) INTO f FROM information_schema.table_constraints
            WHERE table_schema=r.schema_name AND constraint_type='FOREIGN KEY';
        SELECT count(*) INTO v FROM information_schema.views WHERE table_schema=r.schema_name;
        IF (t,i,f,v) IS DISTINCT FROM (r.tables::bigint,r.indexes::bigint,r.fkeys::bigint,r.views::bigint) THEN
            RAISE EXCEPTION 'Structure mismatch in %: tables/indexes/FKs/views = %/%/%/%. Check original DDL files.',r.schema_name,t,i,f,v;
        END IF;
    END LOOP;
    IF EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace
        WHERE c.contype='f' AND NOT c.convalidated AND n.nspname IN ('application','purchasing','sales','warehouse')) THEN
        RAISE EXCEPTION 'Unvalidated foreign key found';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM sales.invoices HAVING count(*)=70510
        AND min(invoicedate)=DATE '2013-01-01' AND max(invoicedate)=DATE '2016-05-31') THEN
        RAISE EXCEPTION 'Invoice history does not match the baseline';
    END IF;
END $check_structure$;
-- Exact reconciliation against the 48 COPY counts observed in the successful import.
-- These are baseline counts for this dataset version, not a byte-for-byte CSV comparison.
DO $check_rows$
DECLARE
    r record;
    actual bigint;
BEGIN
    FOR r IN SELECT * FROM (VALUES
        ('application','cities',37940),
        ('application','cities_archive',28),
        ('application','countries',190),
        ('application','countries_archive',37),
        ('application','deliverymethods',10),
        ('application','deliverymethods_archive',1),
        ('application','paymentmethods',4),
        ('application','paymentmethods_archive',1),
        ('application','people',1111),
        ('application','people_archive',961),
        ('application','stateprovinces',53),
        ('application','stateprovinces_archive',104),
        ('application','systemparameters',1),
        ('application','transactiontypes',13),
        ('application','transactiontypes_archive',1),
        ('purchasing','purchaseorderlines',8367),
        ('purchasing','purchaseorders',2074),
        ('purchasing','suppliercategories',9),
        ('purchasing','suppliercategories_archive',1),
        ('purchasing','suppliers',13),
        ('purchasing','suppliers_archive',13),
        ('purchasing','suppliertransactions',2438),
        ('sales','buyinggroups',2),
        ('sales','buyinggroups_archive',0),
        ('sales','customercategories',8),
        ('sales','customercategories_archive',1),
        ('sales','customers',663),
        ('sales','customers_archive',51),
        ('sales','customertransactions',97147),
        ('sales','invoicelines',228265),
        ('sales','invoices',70510),
        ('sales','orderlines',231412),
        ('sales','orders',73595),
        ('sales','specialdeals',2),
        ('warehouse','coldroomtemperatures',4),
        ('warehouse','coldroomtemperatures_archive',1200000),
        ('warehouse','colors',36),
        ('warehouse','colors_archive',1),
        ('warehouse','packagetypes',14),
        ('warehouse','packagetypes_archive',0),
        ('warehouse','stockgroups',10),
        ('warehouse','stockgroups_archive',1),
        ('warehouse','stockitemholdings',227),
        ('warehouse','stockitems',227),
        ('warehouse','stockitems_archive',444),
        ('warehouse','stockitemstockgroups',442),
        ('warehouse','stockitemtransactions',236667),
        ('warehouse','vehicletemperatures',65998)
    ) AS expected(schema_name, table_name, row_count)
    LOOP
        EXECUTE format('SELECT count(*) FROM %I.%I', r.schema_name, r.table_name) INTO actual;
        IF actual <> r.row_count THEN
            RAISE EXCEPTION 'Row count mismatch for %.%: expected %, got %',
                r.schema_name, r.table_name, r.row_count, actual;
        END IF;
    END LOOP;
    RAISE NOTICE 'All 48 table counts match the observed import baseline.';
END $check_rows$;
    COMMIT;
    \echo 'Repair committed; existing CSV data preserved.'
\endif

-- =====================================================================
-- Step 6: verify the source and warehouse environments.
-- Run these SELECT statements individually in pgAdmin if desired, using
-- the database specified by the preceding connect command.
-- =====================================================================
\connect enterprise_360
SELECT current_database() AS database_name, version() AS postgres_version;
SELECT schema_name FROM information_schema.schemata
WHERE schema_name IN ('staging','dw','analytics') ORDER BY schema_name;
DO $$ BEGIN
    IF (SELECT count(*) FROM information_schema.schemata WHERE schema_name IN ('staging','dw','analytics')) <> 3 THEN
        RAISE EXCEPTION 'Missing warehouse schema';
    END IF;
END $$;

\connect wideworldimporters
SELECT current_database() AS database_name;
-- Actual Day 1 baseline: 48 tables, 127 indexes, 98 foreign keys, 3 views.
WITH schemas(name) AS (VALUES ('application'),('purchasing'),('sales'),('warehouse'),('website'))
SELECT name AS schema_name,
 (SELECT count(*) FROM information_schema.tables t WHERE t.table_schema=name AND t.table_type='BASE TABLE') AS tables,
 (SELECT count(*) FROM pg_indexes i WHERE i.schemaname=name) AS indexes,
 (SELECT count(*) FROM information_schema.table_constraints c WHERE c.table_schema=name AND c.constraint_type='FOREIGN KEY') AS foreign_keys,
 (SELECT count(*) FROM information_schema.views v WHERE v.table_schema=name) AS views
FROM schemas ORDER BY name;

-- Exact counts for the three source facts, compared with observed Day 1 values.
WITH counts AS (
 SELECT 'Sales' AS process, count(*) AS actual_rows, 228265 AS expected_rows FROM sales.invoicelines
 UNION ALL SELECT 'Procurement', count(*), 8367 FROM purchasing.purchaseorderlines
 UNION ALL SELECT 'Inventory', count(*), 236667 FROM warehouse.stockitemtransactions
)
SELECT *, actual_rows = expected_rows AS matches_day1 FROM counts ORDER BY process;

-- Historical sales range: 2013-01-01 to 2016-05-31; 70,510 invoices.
-- Compare Jan-May 2016 with Jan-May 2015, not full-year 2015.
SELECT min(invoicedate) AS earliest_invoice, max(invoicedate) AS latest_invoice,
       count(*) AS total_invoices FROM sales.invoices;

-- Refresh planner statistics (does not change business records).
ANALYZE;
-- Estimated cardinalities for future logical design; not exact counts.
SELECT schemaname AS schema_name, relname AS table_name, n_live_tup AS estimated_records
FROM pg_stat_user_tables WHERE schemaname IN ('application','purchasing','sales','warehouse')
ORDER BY schemaname, relname;

-- Additional validation: verify that existing foreign key constraints are validated.
SELECT n.nspname AS schema_name, c.conname AS unvalidated_foreign_key
FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace
WHERE c.contype='f' AND NOT c.convalidated
AND n.nspname IN ('application','purchasing','sales','warehouse');
-- Expected: zero rows. Full CSV-to-table reconciliation is not performed here.
-- Check structural counts per schema; an overwritten DDL file cannot silently pass.
DO $check_structure$
DECLARE
    r record;
    t bigint; i bigint; f bigint; v bigint;
BEGIN
    FOR r IN SELECT * FROM (VALUES
        ('application',15,24,12,0), ('purchasing',7,26,21,0),
        ('sales',12,52,45,0), ('warehouse',14,25,20,0), ('website',0,0,0,3)
    ) AS expected(schema_name,tables,indexes,fkeys,views)
    LOOP
        SELECT count(*) INTO t FROM information_schema.tables
            WHERE table_schema=r.schema_name AND table_type='BASE TABLE';
        SELECT count(*) INTO i FROM pg_indexes WHERE schemaname=r.schema_name;
        SELECT count(*) INTO f FROM information_schema.table_constraints
            WHERE table_schema=r.schema_name AND constraint_type='FOREIGN KEY';
        SELECT count(*) INTO v FROM information_schema.views WHERE table_schema=r.schema_name;
        IF (t,i,f,v) IS DISTINCT FROM (r.tables::bigint,r.indexes::bigint,r.fkeys::bigint,r.views::bigint) THEN
            RAISE EXCEPTION 'Structure mismatch in %: tables/indexes/FKs/views = %/%/%/%. Check original DDL files.',r.schema_name,t,i,f,v;
        END IF;
    END LOOP;
    IF EXISTS (SELECT 1 FROM pg_constraint c JOIN pg_namespace n ON n.oid=c.connamespace
        WHERE c.contype='f' AND NOT c.convalidated AND n.nspname IN ('application','purchasing','sales','warehouse')) THEN
        RAISE EXCEPTION 'Unvalidated foreign key found';
    END IF;
    IF NOT EXISTS (SELECT 1 FROM sales.invoices HAVING count(*)=70510
        AND min(invoicedate)=DATE '2013-01-01' AND max(invoicedate)=DATE '2016-05-31') THEN
        RAISE EXCEPTION 'Invoice history does not match the baseline';
    END IF;
END $check_structure$;
-- Exact reconciliation against the 48 COPY counts observed in the successful import.
-- These are baseline counts for this dataset version, not a byte-for-byte CSV comparison.
DO $check_rows$
DECLARE
    r record;
    actual bigint;
BEGIN
    FOR r IN SELECT * FROM (VALUES
        ('application','cities',37940),
        ('application','cities_archive',28),
        ('application','countries',190),
        ('application','countries_archive',37),
        ('application','deliverymethods',10),
        ('application','deliverymethods_archive',1),
        ('application','paymentmethods',4),
        ('application','paymentmethods_archive',1),
        ('application','people',1111),
        ('application','people_archive',961),
        ('application','stateprovinces',53),
        ('application','stateprovinces_archive',104),
        ('application','systemparameters',1),
        ('application','transactiontypes',13),
        ('application','transactiontypes_archive',1),
        ('purchasing','purchaseorderlines',8367),
        ('purchasing','purchaseorders',2074),
        ('purchasing','suppliercategories',9),
        ('purchasing','suppliercategories_archive',1),
        ('purchasing','suppliers',13),
        ('purchasing','suppliers_archive',13),
        ('purchasing','suppliertransactions',2438),
        ('sales','buyinggroups',2),
        ('sales','buyinggroups_archive',0),
        ('sales','customercategories',8),
        ('sales','customercategories_archive',1),
        ('sales','customers',663),
        ('sales','customers_archive',51),
        ('sales','customertransactions',97147),
        ('sales','invoicelines',228265),
        ('sales','invoices',70510),
        ('sales','orderlines',231412),
        ('sales','orders',73595),
        ('sales','specialdeals',2),
        ('warehouse','coldroomtemperatures',4),
        ('warehouse','coldroomtemperatures_archive',1200000),
        ('warehouse','colors',36),
        ('warehouse','colors_archive',1),
        ('warehouse','packagetypes',14),
        ('warehouse','packagetypes_archive',0),
        ('warehouse','stockgroups',10),
        ('warehouse','stockgroups_archive',1),
        ('warehouse','stockitemholdings',227),
        ('warehouse','stockitems',227),
        ('warehouse','stockitems_archive',444),
        ('warehouse','stockitemstockgroups',442),
        ('warehouse','stockitemtransactions',236667),
        ('warehouse','vehicletemperatures',65998)
    ) AS expected(schema_name, table_name, row_count)
    LOOP
        EXECUTE format('SELECT count(*) FROM %I.%I', r.schema_name, r.table_name) INTO actual;
        IF actual <> r.row_count THEN
            RAISE EXCEPTION 'Row count mismatch for %.%: expected %, got %',
                r.schema_name, r.table_name, r.row_count, actual;
        END IF;
    END LOOP;
    RAISE NOTICE 'All 48 table counts match the observed import baseline.';
END $check_rows$;
\echo 'SUCCESS: all baseline structural and row-count checks passed.'
