/*
OPTIONAL STRETCH GOAL:
Expand the 1.2M base sales dataset to 6.0M total rows (5x).
Run only after the base generator has completed successfully.
This script adds 4.8M rows. Ensure adequate database/log disk space.
*/

USE Fashion_Relational_Database_Resubmission;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;


DECLARE @ExistingRows BIGINT = (SELECT COUNT_BIG(*) FROM dbo.Sales);
IF @ExistingRows <> 1200001
    THROW 50020, 'Stretch script expects 1,200,001 Sales rows (1.2M generated plus one valid staging demonstration row). Validate before running.', 1;


IF OBJECT_ID('tempdb..#NumbersStretch') IS NOT NULL DROP TABLE #NumbersStretch;
CREATE TABLE #NumbersStretch (n INT NOT NULL PRIMARY KEY);

;WITH D AS
(
    SELECT v.d FROM (VALUES(0),(1),(2),(3),(4),(5),(6),(7),(8),(9)) v(d)
),
N AS
(
    SELECT TOP (100000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM D a CROSS JOIN D b CROSS JOIN D c CROSS JOIN D d CROSS JOIN D e
)
INSERT #NumbersStretch(n)
SELECT CONVERT(INT,n) FROM N;


DECLARE @Start BIGINT = 1200002;
DECLARE @End BIGINT;
DECLARE @Batch INT = 100000;
DECLARE @Target BIGINT = 6000001;

WHILE @Start <= @Target
BEGIN
    SET @End = CASE WHEN @Start + @Batch - 1 > @Target THEN @Target ELSE @Start + @Batch - 1 END;

    BEGIN TRANSACTION;

    ;WITH Generated AS
    (
        SELECT
            n = @Start + t.n - 1,
            SaleDate = DATEADD(DAY, CONVERT(INT, (@Start + t.n - 2) % 730), CONVERT(date,'20250101',112))
        FROM #NumbersStretch t
        WHERE @Start + t.n - 1 <= @End
    ),
    Shaped AS
    (
        SELECT
            g.n, g.SaleDate,
            ProductID = CONVERT(INT, ((g.n * 17) % 500) + 1),
            StoreID = CONVERT(INT, ((g.n * 13) % 36) + 1),
            Quantity = CONVERT(SMALLINT, ((g.n * 7) % 5) + 1),
            InvoiceNumber = CONCAT('INV', RIGHT(REPLICATE('0',10) + CONVERT(VARCHAR(10), ((g.n - 1) / 3) + 1),10)),
            InvoiceLineNo = CONVERT(SMALLINT, ((g.n - 1) % 3) + 1),
            SeasonName = CASE
                WHEN MONTH(g.SaleDate) IN (1,2) THEN 'Winter'
                WHEN MONTH(g.SaleDate) BETWEEN 3 AND 5 THEN 'Summer'
                WHEN MONTH(g.SaleDate) BETWEEN 6 AND 9 THEN 'Monsoon'
                WHEN MONTH(g.SaleDate) BETWEEN 10 AND 11 THEN 'Diwali'
                ELSE 'End of Season Sale'
            END
        FROM Generated g
    )
    INSERT dbo.Sales
    (
        InvoiceNumber, InvoiceLineNo, ProductID, StoreID, SeasonID,
        SaleDate, Quantity, SellingPrice
    )
    SELECT
        sh.InvoiceNumber, sh.InvoiceLineNo, sh.ProductID, sh.StoreID, se.SeasonID,
        sh.SaleDate, sh.Quantity,
        CAST(p.ListPrice * (0.85 + ((sh.n % 16) * 0.01)) AS DECIMAL(10,2))
    FROM Shaped sh
    JOIN dbo.Products p ON p.ProductID = sh.ProductID
    JOIN dbo.Seasons se
      ON se.SeasonYear = YEAR(sh.SaleDate)
     AND se.SeasonName = sh.SeasonName;

    COMMIT TRANSACTION;
    PRINT CONCAT('Added stretch rows ', @Start, ' through ', @End);
    SET @Start = @End + 1;
END;


/* Add returns for the new rows only. */
INSERT dbo.Returns (SaleID, ReturnDate, ReturnQuantity, Reason)
SELECT s.SaleID, DATEADD(DAY,3,s.SaleDate), 1,
       CASE s.SaleID % 4 WHEN 0 THEN 'Size issue'
                         WHEN 1 THEN 'Damaged item'
                         WHEN 2 THEN 'Wrong item'
                         ELSE 'Changed mind' END
FROM dbo.Sales s
WHERE s.SaleID > 1200001
  AND s.SaleID % 50 = 0
  AND s.Quantity >= 1;


SELECT COUNT_BIG(*) AS TotalSalesRows_AfterStretch FROM dbo.Sales;

