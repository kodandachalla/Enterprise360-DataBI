-- Run from the project root using psql. The default mode only validates.
-- 00_run_setup.sh selects setup for an empty source or repair for an existing one.
-- Dataset and DDL: https://github.com/NVIDIA/auto-ontology-eval/tree/main/datasets/wideworldimporters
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

-- Only the two write modes may create missing databases and the target schema.
SELECT (:setup)::boolean OR (:repair)::boolean AS prepare \gset
\if :prepare
    \connect postgres
    -- CREATE DATABASE cannot execute inside a transaction. Generate only missing databases.
    SELECT format('CREATE DATABASE %I', n)
    FROM (VALUES ('wideworldimporters'), ('enterprise_360')) AS d(n)
    WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = d.n)
    \gexec

    \connect enterprise_360
    -- The ETL and reporting queries use the same warehouse schema.
    CREATE SCHEMA IF NOT EXISTS dw;
\endif
\connect wideworldimporters
BEGIN;
\if :setup
    -- Refuse setup if business schemas already exist, to prevent duplicate imports.
    SELECT NOT EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN ('application','purchasing','sales','warehouse','website')
    ) AS source_is_empty \gset
    \if :source_is_empty
        \echo 'Empty source confirmed.'
    \else
        DO $$ BEGIN RAISE EXCEPTION 'Source already exists: use validation or repair mode'; END $$;
    \endif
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
\elif :repair
    -- Fill in missing indexes or views only for a recognized installation.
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
\else
    \echo 'Validating the existing installation.'
\endif

-- All three modes use the same checks before committing the source transaction.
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

-- Reconcile every source table against the counts from the original CSV import.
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

\if :setup
    ANALYZE;
\endif
COMMIT;

-- Summarize the source and verify the warehouse schema.
WITH schemas(name) AS (VALUES ('application'),('purchasing'),('sales'),('warehouse'),('website'))
SELECT name AS schema_name,
 (SELECT count(*) FROM information_schema.tables t WHERE t.table_schema=name AND t.table_type='BASE TABLE') AS tables,
 (SELECT count(*) FROM pg_indexes i WHERE i.schemaname=name) AS indexes,
 (SELECT count(*) FROM information_schema.table_constraints c WHERE c.table_schema=name AND c.constraint_type='FOREIGN KEY') AS foreign_keys,
 (SELECT count(*) FROM information_schema.views v WHERE v.table_schema=name) AS views
FROM schemas ORDER BY name;
SELECT min(invoicedate) AS earliest_invoice, max(invoicedate) AS latest_invoice,
       count(*) AS total_invoices FROM sales.invoices;

\connect enterprise_360
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM information_schema.schemata WHERE schema_name = 'dw') THEN
        RAISE EXCEPTION 'Missing warehouse schema: dw';
    END IF;
END $$;
\echo 'SUCCESS: source structure, all 48 row counts and warehouse schema verified.'
