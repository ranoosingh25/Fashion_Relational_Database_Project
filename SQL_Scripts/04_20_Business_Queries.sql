/* 20 BUSINESS QUERIES - run after data generation and staging/load script */
USE Fashion_Relational_Database_Resubmission;
GO

/* Q01. Overall sales KPIs */
SELECT COUNT_BIG(*) AS SalesLines,
       SUM(CONVERT(BIGINT,Quantity)) AS UnitsSold,
       SUM(CONVERT(DECIMAL(19,2),Quantity) * SellingPrice) AS GrossRevenue
FROM dbo.Sales;


/* Q02. Return rate (aggregate returns before joining to avoid row multiplication) */
WITH SalesTotals AS
(
    SELECT SUM(CONVERT(BIGINT,Quantity)) AS UnitsSold FROM dbo.Sales
),
ReturnTotals AS
(
    SELECT SUM(CONVERT(BIGINT,ReturnQuantity)) AS UnitsReturned FROM dbo.Returns
)
SELECT s.UnitsSold, COALESCE(r.UnitsReturned,0) AS UnitsReturned,
       CAST(100.0 * COALESCE(r.UnitsReturned,0) / NULLIF(s.UnitsSold,0) AS DECIMAL(10,2)) AS ReturnRatePct
FROM SalesTotals s CROSS JOIN ReturnTotals r;


/* Q03. Sell-through rate using latest inventory snapshot per product/store/season */
WITH LatestInventory AS
(
    SELECT ProductID, StoreID, StockQuantity,
           ROW_NUMBER() OVER
(
    PARTITION BY ProductID, StoreID, SeasonID
    ORDER BY SnapshotDate DESC, InventoryID DESC
) AS rn
    FROM dbo.Inventory
),
Stock AS
(
    SELECT SUM(CONVERT(BIGINT,StockQuantity)) AS EndingStock
    FROM LatestInventory WHERE rn = 1
),
Sold AS
(
    SELECT SUM(CONVERT(BIGINT,Quantity)) AS UnitsSold FROM dbo.Sales
)
SELECT Sold.UnitsSold, Stock.EndingStock,
       CAST(100.0 * Sold.UnitsSold / NULLIF(Sold.UnitsSold + Stock.EndingStock,0) AS DECIMAL(10,2)) AS SellThroughRatePct
FROM Sold CROSS JOIN Stock;


/* Q04. Monthly sales revenue */
SELECT YEAR(SaleDate) AS SalesYear, MONTH(SaleDate) AS SalesMonth,
       COUNT_BIG(*) AS SalesLines, SUM(Quantity) AS UnitsSold,
       SUM(CONVERT(DECIMAL(19,2),Quantity) * SellingPrice) AS Revenue
FROM dbo.Sales
GROUP BY YEAR(SaleDate), MONTH(SaleDate)
ORDER BY SalesYear, SalesMonth;


/* Q05. Store/channel performance */
SELECT st.StoreID, st.StoreName, st.City, st.Channel,
       COUNT_BIG(s.SaleID) AS SalesLines,
       SUM(CONVERT(BIGINT,s.Quantity)) AS UnitsSold,
       SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice) AS Revenue
FROM dbo.Stores st
LEFT JOIN dbo.Sales s ON s.StoreID = st.StoreID
GROUP BY st.StoreID, st.StoreName, st.City, st.Channel
ORDER BY Revenue DESC;


/* Q06. Top 10 products by units sold */
SELECT TOP (10) p.SKU, p.ProductName, p.Category,
       SUM(CONVERT(BIGINT,s.Quantity)) AS UnitsSold,
       SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice) AS Revenue
FROM dbo.Products p
JOIN dbo.Sales s ON s.ProductID = p.ProductID
GROUP BY p.SKU, p.ProductName, p.Category
ORDER BY UnitsSold DESC, Revenue DESC;


/* Q07. Category-wise revenue contribution */
SELECT p.Category,
       SUM(CONVERT(BIGINT,s.Quantity)) AS UnitsSold,
       SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice) AS Revenue,
       CAST(100.0 * SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice)
            / NULLIF(SUM(SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice)) OVER (),0)
            AS DECIMAL(8,2)) AS RevenueSharePct
FROM dbo.Products p
JOIN dbo.Sales s ON s.ProductID = p.ProductID
GROUP BY p.Category
ORDER BY Revenue DESC;


/* Q08. Season-wise sales performance */
SELECT se.SeasonYear, se.SeasonName,
       COUNT_BIG(s.SaleID) AS SalesLines,
       SUM(CONVERT(BIGINT,s.Quantity)) AS UnitsSold,
       SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice) AS Revenue
FROM dbo.Seasons se
LEFT JOIN dbo.Sales s ON s.SeasonID = se.SeasonID
GROUP BY se.SeasonYear, se.SeasonName
ORDER BY se.SeasonYear, Revenue DESC;
GO

/* Q09. Return analysis by product */
SELECT p.SKU, p.ProductName,
       SUM(CONVERT(BIGINT,r.ReturnQuantity)) AS UnitsReturned,
       COUNT_BIG(r.ReturnID) AS ReturnLines
FROM dbo.Returns r
JOIN dbo.Sales s ON s.SaleID = r.SaleID
JOIN dbo.Products p ON p.ProductID = s.ProductID
GROUP BY p.SKU, p.ProductName
ORDER BY UnitsReturned DESC;


/* Q10. Latest inventory by store */
WITH LatestInventory AS
(
    SELECT i.*,
           ROW_NUMBER() OVER (PARTITION BY ProductID,StoreID,SeasonID ORDER BY SnapshotDate DESC, InventoryID DESC) AS rn
    FROM dbo.Inventory i
)
SELECT st.StoreName, st.City,
       SUM(CONVERT(BIGINT,li.StockQuantity)) AS LatestAvailableStock,
       COUNT(DISTINCT li.ProductID) AS ProductCount
FROM LatestInventory li
JOIN dbo.Stores st ON st.StoreID = li.StoreID
WHERE li.rn = 1
GROUP BY st.StoreName, st.City
ORDER BY LatestAvailableStock DESC;


/* Q11. Products with no sales */
SELECT p.ProductID, p.SKU, p.ProductName
FROM dbo.Products p
WHERE NOT EXISTS (SELECT 1 FROM dbo.Sales s WHERE s.ProductID = p.ProductID)
ORDER BY p.SKU;


/* Q12. High-value sale lines */
SELECT TOP (100) s.SaleID, s.InvoiceNumber, p.ProductName,
       s.Quantity, s.SellingPrice,
       CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice AS LineValue
FROM dbo.Sales s
JOIN dbo.Products p ON p.ProductID = s.ProductID
WHERE CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice >= 5000
ORDER BY LineValue DESC;


/* Q13. CASE-based transaction classification */
WITH ClassifiedSales AS
(
    SELECT
        Quantity,
        CONVERT(DECIMAL(19,2),Quantity) * SellingPrice AS LineValue,
        CASE
            WHEN CONVERT(DECIMAL(19,2),Quantity) * SellingPrice >= 10000
                THEN 'High'
            WHEN CONVERT(DECIMAL(19,2),Quantity) * SellingPrice >= 5000
                THEN 'Medium'
            ELSE 'Standard'
        END AS ValueBand
    FROM dbo.Sales
)
SELECT
    ValueBand,
    COUNT_BIG(*) AS SalesLines,
    SUM(CONVERT(BIGINT,Quantity)) AS UnitsSold,
    SUM(LineValue) AS TotalRevenue
FROM ClassifiedSales
GROUP BY ValueBand
ORDER BY TotalRevenue DESC;


/* Q14. Running daily revenue total */
WITH DailyRevenue AS
(
    SELECT SaleDate,
           SUM(CONVERT(DECIMAL(19,2),Quantity) * SellingPrice) AS Revenue
    FROM dbo.Sales
    GROUP BY SaleDate
)
SELECT SaleDate, Revenue,
       SUM(Revenue) OVER (ORDER BY SaleDate ROWS UNBOUNDED PRECEDING) AS RunningRevenue
FROM DailyRevenue
ORDER BY SaleDate;


/* Q15. Product revenue ranking */
WITH ProductRevenue AS
(
    SELECT p.ProductID, p.SKU, p.ProductName,
           SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice) AS Revenue
    FROM dbo.Products p
    JOIN dbo.Sales s ON s.ProductID = p.ProductID
    GROUP BY p.ProductID, p.SKU, p.ProductName
)
SELECT *, RANK() OVER (ORDER BY Revenue DESC) AS RevenueRank
FROM ProductRevenue
ORDER BY RevenueRank, SKU;


/* Q16. Month-over-month revenue using CTE and LAG */
WITH Monthly AS
(
    SELECT DATEFROMPARTS(YEAR(SaleDate),MONTH(SaleDate),1) AS MonthStart,
           SUM(CONVERT(DECIMAL(19,2),Quantity) * SellingPrice) AS Revenue
    FROM dbo.Sales
    GROUP BY DATEFROMPARTS(YEAR(SaleDate),MONTH(SaleDate),1)
)
SELECT MonthStart, Revenue,
       LAG(Revenue) OVER (ORDER BY MonthStart) AS PreviousMonthRevenue,
       Revenue - LAG(Revenue) OVER (ORDER BY MonthStart) AS RevenueChange
FROM Monthly
ORDER BY MonthStart;


/* Q17. Products above average product revenue */
WITH ProductRevenue AS
(
    SELECT p.ProductID, p.ProductName,
           SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice) AS Revenue
    FROM dbo.Products p
    JOIN dbo.Sales s ON s.ProductID = p.ProductID
    GROUP BY p.ProductID, p.ProductName
)
SELECT *
FROM ProductRevenue
WHERE Revenue > (SELECT AVG(Revenue) FROM ProductRevenue)
ORDER BY Revenue DESC;


/* Q18. Sales with return status */
WITH SalesStatus AS
(
    SELECT
        s.SaleID,
        s.Quantity,
        CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice AS LineValue,
        CASE
            WHEN EXISTS
            (
                SELECT 1
                FROM dbo.Returns r
                WHERE r.SaleID = s.SaleID
            )
            THEN 'Returned'
            ELSE 'Not Returned'
        END AS ReturnStatus
    FROM dbo.Sales s
)
SELECT
    ReturnStatus,
    COUNT_BIG(*) AS SalesLines,
    SUM(CONVERT(BIGINT,Quantity)) AS UnitsSold,
    SUM(LineValue) AS TotalRevenue
FROM SalesStatus
GROUP BY ReturnStatus
ORDER BY ReturnStatus;


/* Q19. Online versus offline performance */
SELECT st.Channel,
       COUNT_BIG(*) AS SalesLines,
       SUM(CONVERT(BIGINT,s.Quantity)) AS UnitsSold,
       SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice) AS Revenue
FROM dbo.Sales s
JOIN dbo.Stores st ON st.StoreID = s.StoreID
GROUP BY st.Channel
ORDER BY Revenue DESC;


/* Q20. Weeks of stock cover by product, using latest stock and trailing 90-day sales */
WITH LatestInventory AS
(
    SELECT ProductID, StoreID, StockQuantity,
           ROW_NUMBER() OVER (PARTITION BY ProductID,StoreID,SeasonID ORDER BY SnapshotDate DESC,InventoryID DESC) AS rn
    FROM dbo.Inventory
),
StockByProduct AS
(
    SELECT ProductID, SUM(CONVERT(BIGINT,StockQuantity)) AS LatestStock
    FROM LatestInventory
    WHERE rn = 1
    GROUP BY ProductID
),
Sales90 AS
(
    SELECT ProductID, SUM(CONVERT(BIGINT,Quantity)) AS UnitsLast90Days
    FROM dbo.Sales
    WHERE SaleDate >= DATEADD(DAY,-90,(SELECT MAX(SaleDate) FROM dbo.Sales))
    GROUP BY ProductID
)
SELECT p.SKU, p.ProductName,
       COALESCE(st.LatestStock,0) AS LatestStock,
       COALESCE(s90.UnitsLast90Days,0) AS UnitsLast90Days,
       CAST(COALESCE(s90.UnitsLast90Days,0) / 13.0 AS DECIMAL(12,2)) AS AvgWeeklyUnits,
       CAST(COALESCE(st.LatestStock,0) / NULLIF(COALESCE(s90.UnitsLast90Days,0) / 13.0,0)
            AS DECIMAL(12,2)) AS WeeksOfStockCover
FROM dbo.Products p
LEFT JOIN StockByProduct st ON st.ProductID = p.ProductID
LEFT JOIN Sales90 s90 ON s90.ProductID = p.ProductID
ORDER BY WeeksOfStockCover;




