/*
PERFORMANCE TESTING
Run after data generation. Capture actual execution plans and Messages-tab
STATISTICS IO/TIME output for each BEFORE and AFTER run.
Do not invent or manually estimate timings. Run each query at least 3 times
and record a representative/median measurement in the report.
*/

USE Fashion_Relational_Database_Resubmission;
GO
SET NOCOUNT ON;
SET STATISTICS IO ON;
SET STATISTICS TIME ON;


/* BEFORE: benchmark 1 - date-range sales aggregation */
SELECT s.StoreID, COUNT_BIG(*) AS SalesLines,
       SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice) AS Revenue
FROM dbo.Sales s
WHERE s.SaleDate >= '2026-01-01'
  AND s.SaleDate <  '2027-01-01'
GROUP BY s.StoreID
ORDER BY Revenue DESC;


/* BEFORE: benchmark 2 - product sales aggregation */
SELECT s.ProductID,
       SUM(CONVERT(BIGINT,s.Quantity)) AS UnitsSold,
       SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice) AS Revenue
FROM dbo.Sales s
GROUP BY s.ProductID
ORDER BY Revenue DESC;


/* BEFORE: benchmark 3 - store/date aggregation */
SELECT s.StoreID, CONVERT(date,s.SaleDate) AS SaleDate,
       SUM(CONVERT(BIGINT,s.Quantity)) AS UnitsSold
FROM dbo.Sales s
WHERE s.SaleDate >= '2026-10-01'
  AND s.SaleDate <  '2027-01-01'
GROUP BY s.StoreID, CONVERT(date,s.SaleDate);


/* Add indexes after collecting the BEFORE metrics. */
IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = 'IX_Sales_SaleDate_Store'
               AND object_id = OBJECT_ID('dbo.Sales'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_Sales_SaleDate_Store
    ON dbo.Sales (SaleDate, StoreID)
    INCLUDE (Quantity, SellingPrice);
END;


IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = 'IX_Sales_Product'
               AND object_id = OBJECT_ID('dbo.Sales'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_Sales_Product
    ON dbo.Sales (ProductID)
    INCLUDE (Quantity, SellingPrice);
END;


IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = 'IX_Sales_Store_SaleDate'
               AND object_id = OBJECT_ID('dbo.Sales'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_Sales_Store_SaleDate
    ON dbo.Sales (StoreID, SaleDate)
    INCLUDE (Quantity);
END;

UPDATE STATISTICS dbo.Sales WITH FULLSCAN;


/* AFTER: rerun exactly the same three queries. */
SELECT s.StoreID, COUNT_BIG(*) AS SalesLines,
       SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice) AS Revenue
FROM dbo.Sales s
WHERE s.SaleDate >= '2026-01-01'
  AND s.SaleDate <  '2027-01-01'
GROUP BY s.StoreID
ORDER BY Revenue DESC;


SELECT s.ProductID,
       SUM(CONVERT(BIGINT,s.Quantity)) AS UnitsSold,
       SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice) AS Revenue
FROM dbo.Sales s
GROUP BY s.ProductID
ORDER BY Revenue DESC;


SELECT s.StoreID, CONVERT(date,s.SaleDate) AS SaleDate,
       SUM(CONVERT(BIGINT,s.Quantity)) AS UnitsSold
FROM dbo.Sales s
WHERE s.SaleDate >= '2026-10-01'
  AND s.SaleDate <  '2027-01-01'
GROUP BY s.StoreID, CONVERT(date,s.SaleDate);


/* Verify index definitions and table row count. */
EXEC sys.sp_helpindex N'dbo.Sales';
SELECT COUNT_BIG(*) AS SalesRows FROM dbo.Sales;


SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;


/*
Benchmark recording template (fill from actual SSMS Messages output):
Query | Before logical reads | After logical reads | Before CPU ms | After CPU ms
Q1    |                      |                     |               |
Q2    |                      |                     |               |
Q3    |                      |                     |               |

Elapsed time is affected by hardware, SQL Server edition, cache state and
other workloads. The assignment's <2 second target must be measured on the
actual submission environment; it cannot be guaranteed by a script alone.
*/



