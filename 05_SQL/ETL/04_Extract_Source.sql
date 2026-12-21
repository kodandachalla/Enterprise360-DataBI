-- Task 4: extract a consistent source snapshot using client-side CSV files.
BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY;

-- Keep only the people who issued invoices.
\copy (SELECT DISTINCT i.salespersonpersonid, p.fullname FROM sales.invoices i JOIN application.people p ON p.personid=i.salespersonpersonid ORDER BY 1) TO 'salesperson.csv' CSV

-- Preserve products without a color and customers without a buying group.
\copy (SELECT s.stockitemid,s.stockitemname,c.colorname,s.brand,s.size FROM warehouse.stockitems s LEFT JOIN warehouse.colors c ON c.colorid=s.colorid ORDER BY 1) TO 'product.csv' CSV
\copy (SELECT c.customerid,c.customername,cc.customercategoryname,bg.buyinggroupname,ci.cityname,sp.stateprovincename,co.countryname FROM sales.customers c JOIN sales.customercategories cc ON cc.customercategoryid=c.customercategoryid LEFT JOIN sales.buyinggroups bg ON bg.buyinggroupid=c.buyinggroupid JOIN application.cities ci ON ci.cityid=c.deliverycityid JOIN application.stateprovinces sp ON sp.stateprovinceid=ci.stateprovinceid JOIN application.countries co ON co.countryid=sp.countryid ORDER BY 1) TO 'customer.csv' CSV
\copy (SELECT packagetypeid,packagetypename FROM warehouse.packagetypes ORDER BY 1) TO 'package.csv' CSV
\copy (SELECT stockgroupid,stockgroupname FROM warehouse.stockgroups ORDER BY 1) TO 'group.csv' CSV

-- Each product and stock group pair must appear once before weighting.
\copy (SELECT DISTINCT stockitemid,stockgroupid FROM warehouse.stockitemstockgroups ORDER BY 1,2) TO 'bridge.csv' CSV

-- Use the invoice header for both customer roles and the line for each amount.
\copy (SELECT il.invoicelineid,i.invoiceid,i.invoicedate,il.stockitemid,i.customerid,i.billtocustomerid,i.salespersonpersonid,il.packagetypeid,il.quantity,il.extendedprice-il.taxamount,il.taxamount,il.lineprofit FROM sales.invoicelines il JOIN sales.invoices i ON i.invoiceid=il.invoiceid ORDER BY 1) TO 'fact.csv' CSV

-- Compute independent controls from the lines before any joins.
\copy (SELECT COUNT(*),COUNT(DISTINCT invoiceid),SUM(quantity),SUM(extendedprice-taxamount),SUM(taxamount),SUM(lineprofit) FROM sales.invoicelines) TO 'totals.csv' CSV
COMMIT;
