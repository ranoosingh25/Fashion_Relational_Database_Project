/* FINAL VALIDATION AND RECONCILIATION CHECKS */
USE Fashion_Relational_Database_Resubmission;
GO

/* Required row counts */
SELECT 'Products' AS TableName, COUNT_BIG(*) AS Row_Count FROM dbo.Products
UNION ALL SELECT 'Stores', COUNT_BIG(*) FROM dbo.Stores
UNION ALL SELECT 'Seasons', COUNT_BIG(*) FROM dbo.Seasons
UNION ALL SELECT 'Sales', COUNT_BIG(*) FROM dbo.Sales
UNION ALL SELECT 'Returns', COUNT_BIG(*) FROM dbo.Returns
UNION ALL SELECT 'Inventory', COUNT_BIG(*) FROM dbo.Inventory
UNION ALL SELECT 'ErrorLog', COUNT_BIG(*) FROM dbo.ErrorLog
UNION ALL SELECT 'ProductSeasons', COUNT_BIG(*) FROM dbo.ProductSeasons;


/* Zero-orphan checks across all fact relationships */
SELECT 'Sales -> Products' AS Relationship, COUNT_BIG(*) AS OrphanRows
FROM dbo.Sales s LEFT JOIN dbo.Products p ON p.ProductID=s.ProductID WHERE p.ProductID IS NULL
UNION ALL
SELECT 'Sales -> Stores', COUNT_BIG(*)
FROM dbo.Sales s LEFT JOIN dbo.Stores st ON st.StoreID=s.StoreID WHERE st.StoreID IS NULL
UNION ALL
SELECT 'Sales -> Seasons', COUNT_BIG(*)
FROM dbo.Sales s LEFT JOIN dbo.Seasons se ON se.SeasonID=s.SeasonID WHERE se.SeasonID IS NULL
UNION ALL
SELECT 'Returns -> Sales', COUNT_BIG(*)
FROM dbo.Returns r LEFT JOIN dbo.Sales s ON s.SaleID=r.SaleID WHERE s.SaleID IS NULL
UNION ALL
SELECT 'Inventory -> Products', COUNT_BIG(*)
FROM dbo.Inventory i LEFT JOIN dbo.Products p ON p.ProductID=i.ProductID WHERE p.ProductID IS NULL
UNION ALL
SELECT 'Inventory -> Stores', COUNT_BIG(*)
FROM dbo.Inventory i LEFT JOIN dbo.Stores st ON st.StoreID=i.StoreID WHERE st.StoreID IS NULL
UNION ALL
SELECT 'Inventory -> Seasons', COUNT_BIG(*)
FROM dbo.Inventory i LEFT JOIN dbo.Seasons se ON se.SeasonID=i.SeasonID WHERE se.SeasonID IS NULL;


/* Return quantities must not exceed sold quantities per sale line. */
WITH Returned AS
(
    SELECT SaleID, SUM(CONVERT(INT,ReturnQuantity)) AS ReturnedQty
    FROM dbo.Returns
    GROUP BY SaleID
)
SELECT COUNT_BIG(*) AS SaleLinesWithExcessReturns
FROM Returned r
JOIN dbo.Sales s ON s.SaleID=r.SaleID
WHERE r.ReturnedQty > s.Quantity;


/* Season-date consistency */
SELECT COUNT_BIG(*) AS SalesOutsideSeason
FROM dbo.Sales s
JOIN dbo.Seasons se ON se.SeasonID=s.SeasonID
WHERE s.SaleDate < se.StartDate OR s.SaleDate > se.EndDate;


/* Source-total reconciliation: independent totals must agree. */
SELECT
    (SELECT COUNT_BIG(*) FROM dbo.Sales) AS SalesTableRows,
    (SELECT COUNT_BIG(*) FROM dbo.Sales s JOIN dbo.Products p ON p.ProductID=s.ProductID) AS SalesJoinedToProducts,
    (SELECT COUNT_BIG(*) FROM dbo.Sales s JOIN dbo.Stores st ON st.StoreID=s.StoreID) AS SalesJoinedToStores,
    (SELECT COUNT_BIG(*) FROM dbo.Sales s JOIN dbo.Seasons se ON se.SeasonID=s.SeasonID) AS SalesJoinedToSeasons;


DBCC CHECKDB (N'Fashion_Relational_Database_Resubmission') WITH NO_INFOMSGS;

