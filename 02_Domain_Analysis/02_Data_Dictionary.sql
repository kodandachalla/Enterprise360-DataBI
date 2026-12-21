-- Enterprise 360 | Source data dictionary for Wide World Importers
-- Run through 02_run_data_dictionary.sh. Each \g writes one local CSV.
\pset format csv
\pset footer off
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;

-- Keep the source column and inventory queries in psql variables. The seven
-- exports share one ETL selection without creating database objects.
SELECT
$fields$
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
       s.source_table IS NOT NULL AS selected_table,
       coalesce(a.attname::text = ANY(s.fields), false) AS used_in_etl
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
JOIN pg_attribute a ON a.attrelid = c.oid
LEFT JOIN source_fields s ON s.source_table = c.oid
LEFT JOIN column_keys k ON k.conrelid = c.oid AND k.source_num = a.attnum
WHERE c.relkind IN ('r','p') AND a.attnum > 0 AND NOT a.attisdropped
  AND n.nspname IN ('application','sales','purchasing','warehouse')
$fields$ AS fields,
$inventory$
SELECT table_schema AS schema_name, table_name, count(*) AS column_count,
       CASE WHEN selected_table THEN 'SELECTED'
            WHEN right(table_name, 8) = '_archive' THEN 'ARCHIVE'
            ELSE 'NOT SELECTED' END AS project_usage
FROM fields
GROUP BY table_schema, table_name, selected_table
$inventory$ AS inventory
\gset

-- 1. Build one exact COUNT(*) per table, including empty and archive tables.
-- Quote each identifier with %I and store the combined query in :row_counts.
WITH fields AS (:fields), inventory AS (:inventory)
SELECT string_agg(format(
    'SELECT %L AS schema_name, %L AS table_name, count(*) AS records FROM %I.%I',
    schema_name, table_name, schema_name, table_name), ' UNION ALL ') AS row_counts
FROM inventory
\gset

WITH fields AS (:fields), inventory AS (:inventory), row_counts AS (:row_counts)
SELECT i.schema_name, i.table_name, r.records, i.project_usage, i.column_count,
       count(*) FILTER (WHERE f.used_in_etl) AS etl_column_count,
       count(*) FILTER (WHERE f.key_type LIKE '%PK%') AS pk_columns,
       count(*) FILTER (WHERE f.key_type LIKE '%FK%') AS fk_columns
FROM inventory i
JOIN row_counts r USING (schema_name, table_name)
JOIN fields f ON f.table_schema = i.schema_name AND f.table_name = i.table_name
GROUP BY i.schema_name, i.table_name, r.records, i.project_usage, i.column_count
ORDER BY i.schema_name, i.table_name
\g 01_48_Source_Tables_Inventory.csv

-- 2. Detailed metadata for every column across all 48 source tables.
WITH fields AS (:fields), inventory AS (:inventory)
SELECT f.table_schema, f.table_name, f.ordinal_position, f.column_name,
       c.data_type, c.character_maximum_length, c.numeric_precision, c.numeric_scale,
       f.is_nullable, c.column_default, f.formatted_type, f.key_type, f.referenced_column,
       i.project_usage, f.used_in_etl
FROM fields f
JOIN information_schema.columns c USING (table_schema, table_name, column_name)
JOIN inventory i ON i.schema_name = f.table_schema AND i.table_name = f.table_name
ORDER BY f.table_schema, f.table_name, f.ordinal_position
\g 02_48_Source_Tables_557_Columns.csv

-- 3. Show how each of the 14 tables contributes to the 45 selected columns.
WITH fields AS (:fields), inventory AS (:inventory)
SELECT i.schema_name, i.table_name, i.column_count AS available_columns,
       count(*) FILTER (WHERE f.used_in_etl) AS selected_etl_columns,
       count(*) FILTER (WHERE NOT f.used_in_etl) AS excluded_columns,
       string_agg(f.column_name, ', ' ORDER BY f.ordinal_position)
           FILTER (WHERE f.used_in_etl) AS selected_column_names
FROM inventory i
JOIN fields f ON f.table_schema = i.schema_name AND f.table_name = i.table_name
WHERE i.project_usage = 'SELECTED'
GROUP BY i.schema_name, i.table_name, i.column_count
ORDER BY i.schema_name, i.table_name
\g 03_14_Selected_Tables.csv

-- 4. All 177 columns available in the 14 selected tables.
WITH fields AS (:fields), inventory AS (:inventory)
SELECT f.table_schema || '.' || f.table_name AS "Table name",
       f.column_name AS "Column name",
       f.formatted_type || coalesce(' (' || f.key_type || ')', '') AS "Data type and key"
FROM fields f
JOIN inventory i ON i.schema_name = f.table_schema AND i.table_name = f.table_name
WHERE i.project_usage = 'SELECTED'
ORDER BY f.table_schema, f.table_name, f.ordinal_position
\g 04_14_Selected_Tables_177_Available_Columns.csv

-- 5. The 45 columns used by the ETL.
WITH fields AS (:fields)
SELECT table_schema || '.' || table_name AS "Table name",
       column_name AS "Column name",
       formatted_type || coalesce(' (' || key_type || ')', '') AS "Data type and key"
FROM fields
WHERE used_in_etl
ORDER BY table_schema, table_name, ordinal_position
\g 05_45_ETL_Columns_Selected_From_177.csv

-- 6. Primary keys declared in the source database.
WITH fields AS (:fields), inventory AS (:inventory)
SELECT ns.nspname AS schema_name, t.relname AS table_name,
       c.conname AS constraint_name, pg_get_constraintdef(c.oid) AS primary_key_definition
FROM pg_constraint c
JOIN pg_class t ON t.oid = c.conrelid
JOIN pg_namespace ns ON ns.oid = t.relnamespace
JOIN inventory i ON i.schema_name = ns.nspname AND i.table_name = t.relname
WHERE c.contype = 'p'
ORDER BY ns.nspname, t.relname
\g 06_48_Source_Tables_Primary_Keys.csv

-- 7. Foreign keys, their targets and validation status.
WITH fields AS (:fields), inventory AS (:inventory)
SELECT ns.nspname AS source_schema, src.relname AS source_table,
       nt.nspname AS referenced_schema, tgt.relname AS referenced_table,
       c.conname AS constraint_name, pg_get_constraintdef(c.oid) AS foreign_key_definition,
       c.convalidated AS is_validated
FROM pg_constraint c
JOIN pg_class src ON src.oid = c.conrelid
JOIN pg_namespace ns ON ns.oid = src.relnamespace
JOIN pg_class tgt ON tgt.oid = c.confrelid
JOIN pg_namespace nt ON nt.oid = tgt.relnamespace
JOIN inventory i ON i.schema_name = ns.nspname AND i.table_name = src.relname
WHERE c.contype = 'f'
ORDER BY ns.nspname, src.relname, c.conname
\g 07_48_Source_Tables_Foreign_Keys.csv

COMMIT;
