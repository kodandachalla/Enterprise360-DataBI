-- Task 3: isolated illustrative sample, PostgreSQL compatible.
-- Run in a fresh session connected to enterprise_360.
-- All objects are temporary; ROLLBACK removes them in PostgreSQL.
BEGIN;
CREATE TEMP TABLE dim_date (date_key INTEGER PRIMARY KEY, full_date DATE NOT NULL, month_number INTEGER NOT NULL, quarter_number INTEGER NOT NULL, semester_number INTEGER NOT NULL, sales_year INTEGER NOT NULL);
CREATE TEMP TABLE dim_customer (customer_key INTEGER PRIMARY KEY, customer_id INTEGER UNIQUE NOT NULL, customer_name VARCHAR(100) NOT NULL, category_name VARCHAR(50), buying_group_name VARCHAR(50), city_name VARCHAR(50), state_name VARCHAR(50), country_name VARCHAR(60));
CREATE TEMP TABLE dim_product (product_key INTEGER PRIMARY KEY, stock_item_id INTEGER UNIQUE NOT NULL, product_name VARCHAR(100) NOT NULL, color_name VARCHAR(20), brand VARCHAR(50), product_size VARCHAR(20));
CREATE TEMP TABLE dim_salesperson (salesperson_key INTEGER PRIMARY KEY, person_id INTEGER UNIQUE NOT NULL, salesperson_name VARCHAR(50) NOT NULL);
CREATE TEMP TABLE dim_package_type (package_type_key INTEGER PRIMARY KEY, package_type_id INTEGER UNIQUE NOT NULL, package_type_name VARCHAR(50) NOT NULL);
CREATE TEMP TABLE dim_stock_group (stock_group_key INTEGER PRIMARY KEY, stock_group_id INTEGER UNIQUE NOT NULL, stock_group_name VARCHAR(50) NOT NULL);
CREATE TEMP TABLE bridge_product_stock_group (product_key INTEGER REFERENCES dim_product(product_key), stock_group_key INTEGER REFERENCES dim_stock_group(stock_group_key), allocation_weight NUMERIC(18,12) NOT NULL CHECK (allocation_weight > 0 AND allocation_weight <= 1), PRIMARY KEY(product_key,stock_group_key));
CREATE TEMP TABLE fact_sales (invoice_line_id INTEGER PRIMARY KEY, invoice_id INTEGER NOT NULL, date_key INTEGER NOT NULL REFERENCES dim_date(date_key), product_key INTEGER NOT NULL REFERENCES dim_product(product_key), customer_key INTEGER NOT NULL REFERENCES dim_customer(customer_key), billing_customer_key INTEGER NOT NULL REFERENCES dim_customer(customer_key), salesperson_key INTEGER NOT NULL REFERENCES dim_salesperson(salesperson_key), package_type_key INTEGER NOT NULL REFERENCES dim_package_type(package_type_key), quantity INTEGER NOT NULL, net_revenue NUMERIC(18,2) NOT NULL, tax_amount NUMERIC(18,2) NOT NULL, gross_profit NUMERIC(18,2) NOT NULL);
-- Synthetic records; not claimed to be actual WWI transactions.
INSERT INTO dim_date VALUES (20150101,'2015-01-01',1,1,1,2015),(20160101,'2016-01-01',1,1,1,2016),(20160201,'2016-02-01',2,1,1,2016);
INSERT INTO dim_customer VALUES (1,1,'Head Office','Retail',NULL,'Lisco','Nebraska','United States'),(2,2,'Branch A','Retail','Group A','Sylvanite','Montana','United States'),(3,3,'Customer B','Wholesale',NULL,'Seattle','Washington','United States');
INSERT INTO dim_product VALUES (1,18,'Example mug','White',NULL,NULL),(2,150,'Example toy',NULL,NULL,NULL);
INSERT INTO dim_salesperson VALUES (1,10,'Salesperson A'),(2,20,'Salesperson B');
INSERT INTO dim_package_type VALUES (1,1,'Each'),(2,2,'Box');
INSERT INTO dim_stock_group VALUES (1,1,'Mugs'),(2,2,'Novelty Items'),(3,3,'Toys');
INSERT INTO bridge_product_stock_group VALUES (1,1,0.5),(1,2,0.5),(2,3,1);
INSERT INTO fact_sales VALUES (1,100,20150101,1,2,1,1,1,10,100,15,40),(2,100,20150101,2,2,1,1,2,5,200,30,80),(3,101,20160101,1,3,3,2,1,20,200,30,90),(4,102,20160101,2,2,1,1,2,10,400,60,160),(5,103,20160201,1,2,1,1,1,15,150,22.50,60),(6,104,20160201,2,3,3,2,2,5,200,30,70);
-- BQ1: What are the revenue and profit by year and month?
SELECT d.sales_year, d.month_number, SUM(f.net_revenue) AS revenue, SUM(f.gross_profit) AS profit FROM fact_sales f JOIN dim_date d ON f.date_key=d.date_key GROUP BY d.sales_year,d.month_number ORDER BY d.sales_year,d.month_number;
-- BQ2: Which stock groups generate the most allocated revenue and profit?
SELECT g.stock_group_name, ROUND(SUM(f.net_revenue*b.allocation_weight),2) AS allocated_revenue, ROUND(SUM(f.gross_profit*b.allocation_weight),2) AS allocated_profit FROM fact_sales f JOIN bridge_product_stock_group b ON f.product_key=b.product_key JOIN dim_stock_group g ON b.stock_group_key=g.stock_group_key GROUP BY g.stock_group_key,g.stock_group_name ORDER BY allocated_revenue DESC,g.stock_group_name;
ROLLBACK;
