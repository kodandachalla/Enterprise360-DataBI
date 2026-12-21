-- Enterprise 360 | Source data dictionary for Wide World Importers
-- Run with 02_run_data_dictionary.sh. It passes queries 2 and 3 from
-- 01_Source_Data_Analysis.sql as :inventory and :fields.
-- Each \g writes the preceding query to a local CSV with column headers.
\pset format csv
\pset footer off
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;

-- 1. Build one exact COUNT(*) per table, including empty and archive tables.
-- Quote each identifier with %I and store the combined query in :row_counts.
WITH inventory AS (:inventory)
SELECT string_agg(format(
    'SELECT %L AS schema_name, %L AS table_name, count(*) AS records FROM %I.%I',
    schema_name, table_name, schema_name, table_name), ' UNION ALL ') AS row_counts
FROM inventory
\gset

WITH inventory AS (:inventory), fields AS (:fields), row_counts AS (:row_counts)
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
WITH inventory AS (:inventory), fields AS (:fields)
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
WITH inventory AS (:inventory), fields AS (:fields)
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
WITH inventory AS (:inventory), fields AS (:fields)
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
WITH inventory AS (:inventory)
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
WITH inventory AS (:inventory)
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
