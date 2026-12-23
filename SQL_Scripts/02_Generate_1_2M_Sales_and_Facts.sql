
/*
FASHION DATABASE - CORRECTED DATA GENERATOR
Target: 1,200,000 Sales
Expected: 24,000 Returns and 180,000 Inventory rows
Synthetic data only.
*/

USE Fashion_Relational_Database_Resubmission;
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

/* SAFETY CHECKS: stop if the starting database is not as expected. */

IF (SELECT COUNT_BIG(*) FROM dbo.Products) <> 500
    THROW 50010, 'Expected 500 Products. Stopped safely.', 1;

IF (SELECT COUNT_BIG(*) FROM dbo.Stores) <> 36
    THROW 50011, 'Expected 36 Stores. Stopped safely.', 1;

IF (SELECT COUNT_BIG(*) FROM dbo.Seasons) <> 10
    THROW 50012, 'Expected 10 Seasons. Stopped safely.', 1;

IF (SELECT COUNT_BIG(*) FROM dbo.ProductSeasons) <> 5000
    THROW 50013, 'Expected 5000 ProductSeasons rows. Stopped safely.', 1;

IF EXISTS (SELECT 1 FROM dbo.Sales)
    THROW 50014, 'Sales is not empty. Do not rerun.', 1;

IF EXISTS (SELECT 1 FROM dbo.Returns)
    THROW 50015, 'Returns is not empty. Stopped safely.', 1;

IF EXISTS (SELECT 1 FROM dbo.Inventory)
    THROW 50016, 'Inventory is not empty. Stopped safely.', 1;






/* STEP 2: Create numbers from 1 to 100,000 using a low-memory method. */

IF OBJECT_ID('tempdb..#Numbers') IS NOT NULL
    DROP TABLE #Numbers;

CREATE TABLE #Numbers
(
    n INT NOT NULL
);

;WITH Digits AS
(
    SELECT v.d
    FROM (VALUES
        (0),(1),(2),(3),(4),
        (5),(6),(7),(8),(9)
    ) v(d)
)
INSERT INTO #Numbers(n)
SELECT
    a.d * 10000 +
    b.d * 1000 +
    c.d * 100 +
    d.d * 10 +
    e.d + 1
FROM Digits a
CROSS JOIN Digits b
CROSS JOIN Digits c
CROSS JOIN Digits d
CROSS JOIN Digits e;

PRINT '100,000 numbers generated successfully.';



/* STEP 3: Generate 1,200,000 sales in batches. */

DECLARE @TargetRows BIGINT = 1200000;
DECLARE @BatchSize INT = 10000;
DECLARE @BatchStart BIGINT = 1;
DECLARE @BatchEnd BIGINT;

WHILE @BatchStart <= @TargetRows
BEGIN
    SET @BatchEnd =
        CASE
            WHEN @BatchStart + @BatchSize - 1 > @TargetRows
                THEN @TargetRows
            ELSE @BatchStart + @BatchSize - 1
        END;

    BEGIN TRY
        BEGIN TRANSACTION;

        ;WITH Generated AS
        (
            SELECT
                n = @BatchStart + t.n - 1,

                /* Corrected date calculation: starts on 2025-01-01 */
                SaleDate = DATEADD
                (
                    DAY,
                    CONVERT(INT, (@BatchStart + t.n - 2) % 730),
                    CONVERT(DATE, '20250101', 112)
                )
            FROM #Numbers t
            WHERE @BatchStart + t.n - 1 <= @BatchEnd
        ),
        Shaped AS
        (
            SELECT
                g.n,
                g.SaleDate,

                ProductID = CONVERT(INT, ((g.n * 17) % 500) + 1),
                StoreID = CONVERT(INT, ((g.n * 13) % 36) + 1),
                Quantity = CONVERT(SMALLINT, ((g.n * 7) % 5) + 1),

                InvoiceNumber = CONCAT
                (
                    'INV',
                    RIGHT
                    (
                        REPLICATE('0', 10) +
                        CONVERT(VARCHAR(10), ((g.n - 1) / 3) + 1),
                        10
                    )
                ),

                InvoiceLineNo =
                    CONVERT(SMALLINT, ((g.n - 1) % 3) + 1),

                SeasonName =
                    CASE
                        WHEN MONTH(g.SaleDate) IN (1,2)
                            THEN 'Winter'
                        WHEN MONTH(g.SaleDate) BETWEEN 3 AND 5
                            THEN 'Summer'
                        WHEN MONTH(g.SaleDate) BETWEEN 6 AND 9
                            THEN 'Monsoon'
                        WHEN MONTH(g.SaleDate) BETWEEN 10 AND 11
                            THEN 'Diwali'
                        ELSE 'End of Season Sale'
                    END
            FROM Generated g
        )
        INSERT INTO dbo.Sales
        (
            InvoiceNumber,
            InvoiceLineNo,
            ProductID,
            StoreID,
            SeasonID,
            SaleDate,
            Quantity,
            SellingPrice
        )
        SELECT
            sh.InvoiceNumber,
            sh.InvoiceLineNo,
            sh.ProductID,
            sh.StoreID,
            se.SeasonID,
            sh.SaleDate,
            sh.Quantity,
            CAST
            (
                p.ListPrice * (0.85 + ((sh.n % 16) * 0.01))
                AS DECIMAL(10,2)
            )
        FROM Shaped sh
        INNER JOIN dbo.Products p
            ON p.ProductID = sh.ProductID
        INNER JOIN dbo.Seasons se
            ON se.SeasonYear = YEAR(sh.SaleDate)
           AND se.SeasonName = sh.SeasonName;

        COMMIT TRANSACTION;

        PRINT CONCAT
        (
            'Successfully loaded rows ',
            @BatchStart,
            ' to ',
            @BatchEnd
        );

    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0
            ROLLBACK TRANSACTION;

        THROW;
    END CATCH;

    SET @BatchStart = @BatchEnd + 1;
END;


/* STEP 4: Generate returns for 2% of sales. */

INSERT INTO dbo.Returns
(
    SaleID,
    ReturnDate,
    ReturnQuantity,
    Reason
)
SELECT
    s.SaleID,
    DATEADD(DAY, 3, s.SaleDate),
    CONVERT(SMALLINT, 1),
    CASE s.SaleID % 4
        WHEN 0 THEN 'Size issue'
        WHEN 1 THEN 'Damaged item'
        WHEN 2 THEN 'Wrong item'
        ELSE 'Changed mind'
    END
FROM dbo.Sales s
WHERE s.SaleID % 50 = 0
  AND s.Quantity >= 1;


/* STEP 5: Generate inventory snapshots. */

INSERT INTO dbo.Inventory
(
    ProductID,
    StoreID,
    SeasonID,
    SnapshotDate,
    StockQuantity
)
SELECT
    p.ProductID,
    st.StoreID,
    se.SeasonID,
    se.EndDate,
    CONVERT
    (
        INT,
        (p.ProductID * 19 + st.StoreID * 7 + se.SeasonID * 11) % 251
    )
FROM dbo.Products p
CROSS JOIN dbo.Stores st
CROSS JOIN dbo.Seasons se;


/* STEP 6: Verify the generated data. */

SELECT 'ProductSeasons' AS TableName, COUNT_BIG(*) AS TotalRows
FROM dbo.ProductSeasons

UNION ALL
SELECT 'Sales', COUNT_BIG(*) FROM dbo.Sales

UNION ALL
SELECT 'Returns', COUNT_BIG(*) FROM dbo.Returns

UNION ALL
SELECT 'Inventory', COUNT_BIG(*) FROM dbo.Inventory;


/* STEP 7: Check season-date mismatches. */

SELECT COUNT_BIG(*) AS SalesWithSeasonDateMismatch
FROM dbo.Sales s
INNER JOIN dbo.Seasons se
    ON se.SeasonID = s.SeasonID
WHERE s.SaleDate < se.StartDate
   OR s.SaleDate > se.EndDate;

SELECT 'ProductSeasons' AS TableName, COUNT_BIG(*) AS TotalRows
FROM dbo.ProductSeasons

UNION ALL
SELECT 'Sales', COUNT_BIG(*) FROM dbo.Sales

UNION ALL
SELECT 'Returns', COUNT_BIG(*) FROM dbo.Returns

UNION ALL
SELECT 'Inventory', COUNT_BIG(*) FROM dbo.Inventory;

