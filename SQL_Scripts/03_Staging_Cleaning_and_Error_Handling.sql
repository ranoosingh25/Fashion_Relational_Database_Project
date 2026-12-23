/*
Run after the schema and (optionally) after the bulk generator.
Demonstrates staging, type conversion, validation, rejected-row logging,
and loading valid rows. Duplicate-safe when rerun against the same target data.
*/

USE Fashion_Relational_Database_Resubmission;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;


IF OBJECT_ID('tempdb..#RawSales') IS NOT NULL DROP TABLE #RawSales;
CREATE TABLE #RawSales
(
    SourceRecordID  VARCHAR(30) NOT NULL,
    InvoiceNumber   VARCHAR(40) NOT NULL,
    InvoiceLineNo   VARCHAR(10) NOT NULL,
    SKU             VARCHAR(30) NOT NULL,
    StoreIDText     VARCHAR(20) NOT NULL,
    SeasonIDText    VARCHAR(20) NOT NULL,
    SaleDateText    VARCHAR(30) NOT NULL,
    QuantityText    VARCHAR(20) NOT NULL,
    SellingPriceText VARCHAR(30) NOT NULL
);

INSERT #RawSales
(
    SourceRecordID, InvoiceNumber, InvoiceLineNo, SKU, StoreIDText,
    SeasonIDText, SaleDateText, QuantityText, SellingPriceText
)
VALUES
('STG-001','STG-INV-001','1','SKU000001','1','2','2025-03-15','2','499.00'),
('STG-002','STG-INV-002','1','SKU000002','1','2','2025-03-16','-3','599.00'),
('STG-003','STG-INV-003','1','SKU-NOT-FOUND','1','2','2025-03-17','1','699.00'),
('STG-004','STG-INV-004','1','SKU000004','9999','2','2025-03-18','1','799.00'),
('STG-005','STG-INV-005','1','SKU000005','1','2','not-a-date','1','899.00');

;WITH Converted AS
(
    SELECT
        r.*,
        TRY_CONVERT(SMALLINT, r.InvoiceLineNo) AS InvoiceLineNoValue,
        TRY_CONVERT(INT, r.StoreIDText) AS StoreIDValue,
        TRY_CONVERT(INT, r.SeasonIDText) AS SeasonIDValue,
        TRY_CONVERT(DATE, r.SaleDateText, 23) AS SaleDateValue,
        TRY_CONVERT(SMALLINT, r.QuantityText) AS QuantityValue,
        TRY_CONVERT(DECIMAL(10,2), r.SellingPriceText) AS SellingPriceValue,
        p.ProductID,
        st.StoreID AS MatchedStoreID,
        se.SeasonID AS MatchedSeasonID
    FROM #RawSales r
    LEFT JOIN dbo.Products p ON p.SKU = r.SKU
    LEFT JOIN dbo.Stores st ON st.StoreID = TRY_CONVERT(INT, r.StoreIDText)
    LEFT JOIN dbo.Seasons se ON se.SeasonID = TRY_CONVERT(INT, r.SeasonIDText)
),
Validated AS
(
    SELECT *,
        CASE
            WHEN InvoiceLineNoValue IS NULL OR InvoiceLineNoValue <= 0 THEN 'Invalid invoice line number'
            WHEN ProductID IS NULL THEN 'Unknown SKU'
            WHEN MatchedStoreID IS NULL THEN 'Unknown StoreID'
            WHEN MatchedSeasonID IS NULL THEN 'Unknown SeasonID'
            WHEN SaleDateValue IS NULL THEN 'Invalid sale date'
            WHEN QuantityValue IS NULL OR QuantityValue <= 0 THEN 'Quantity must be a positive integer'
            WHEN SellingPriceValue IS NULL OR SellingPriceValue <= 0 THEN 'Selling price must be positive'
            WHEN NOT EXISTS
                (SELECT 1 FROM dbo.Seasons sx
                 WHERE sx.SeasonID = MatchedSeasonID
                   AND SaleDateValue BETWEEN sx.StartDate AND sx.EndDate)
                THEN 'Sale date is outside the selected season'
            ELSE NULL
        END AS ValidationError
    FROM Converted
)
INSERT dbo.ErrorLog (SourceTable, SourceRecordID, ErrorReason, RejectedData)
SELECT
    'RawSales',
    SourceRecordID,
    ValidationError,
    CONCAT(
        N'{"InvoiceNumber":"', STRING_ESCAPE(InvoiceNumber,'json'),
        N'","SKU":"', STRING_ESCAPE(SKU,'json'),
        N'","StoreID":"', STRING_ESCAPE(StoreIDText,'json'),
        N'","SaleDate":"', STRING_ESCAPE(SaleDateText,'json'),
        N'","Quantity":"', STRING_ESCAPE(QuantityText,'json'),
        N'","SellingPrice":"', STRING_ESCAPE(SellingPriceText,'json'), N'"}'
    )
FROM Validated v
WHERE v.ValidationError IS NOT NULL
  AND NOT EXISTS
  (
      SELECT 1
      FROM dbo.ErrorLog e
      WHERE e.SourceTable = 'RawSales'
        AND e.SourceRecordID = v.SourceRecordID
  );


;WITH Converted AS
(
    SELECT
        r.*,
        TRY_CONVERT(SMALLINT, r.InvoiceLineNo) AS InvoiceLineNoValue,
        TRY_CONVERT(INT, r.StoreIDText) AS StoreIDValue,
        TRY_CONVERT(INT, r.SeasonIDText) AS SeasonIDValue,
        TRY_CONVERT(DATE, r.SaleDateText, 23) AS SaleDateValue,
        TRY_CONVERT(SMALLINT, r.QuantityText) AS QuantityValue,
        TRY_CONVERT(DECIMAL(10,2), r.SellingPriceText) AS SellingPriceValue,
        p.ProductID,
        st.StoreID AS MatchedStoreID,
        se.SeasonID AS MatchedSeasonID
    FROM #RawSales r
    LEFT JOIN dbo.Products p ON p.SKU = r.SKU
    LEFT JOIN dbo.Stores st ON st.StoreID = TRY_CONVERT(INT, r.StoreIDText)
    LEFT JOIN dbo.Seasons se ON se.SeasonID = TRY_CONVERT(INT, r.SeasonIDText)
),
Validated AS
(
    SELECT *,
        CASE
            WHEN InvoiceLineNoValue IS NULL OR InvoiceLineNoValue <= 0 THEN 1
            WHEN ProductID IS NULL THEN 1
            WHEN MatchedStoreID IS NULL THEN 1
            WHEN MatchedSeasonID IS NULL THEN 1
            WHEN SaleDateValue IS NULL THEN 1
            WHEN QuantityValue IS NULL OR QuantityValue <= 0 THEN 1
            WHEN SellingPriceValue IS NULL OR SellingPriceValue <= 0 THEN 1
            WHEN NOT EXISTS
                (SELECT 1 FROM dbo.Seasons sx
                 WHERE sx.SeasonID = MatchedSeasonID
                   AND SaleDateValue BETWEEN sx.StartDate AND sx.EndDate) THEN 1
            ELSE 0
        END AS IsRejected
    FROM Converted
)
INSERT dbo.Sales
(
    InvoiceNumber, InvoiceLineNo, ProductID, StoreID, SeasonID,
    SaleDate, Quantity, SellingPrice
)
SELECT
    InvoiceNumber, InvoiceLineNoValue, ProductID, MatchedStoreID, MatchedSeasonID,
    SaleDateValue, QuantityValue, SellingPriceValue
FROM Validated v
WHERE v.IsRejected = 0
  AND NOT EXISTS
  (
      SELECT 1
      FROM dbo.Sales s
      WHERE s.InvoiceNumber = v.InvoiceNumber
        AND s.InvoiceLineNo = v.InvoiceLineNoValue
  );

SELECT ErrorID, SourceRecordID, ErrorReason, RejectedAt
FROM dbo.ErrorLog
ORDER BY ErrorID DESC;


USE Fashion_Relational_Database_Resubmission;
GO

SELECT 'Sales' AS TableName, COUNT_BIG(*) AS TotalRows
FROM dbo.Sales
UNION ALL
SELECT 'ErrorLog', COUNT_BIG(*)
FROM dbo.ErrorLog;

SELECT SaleID, InvoiceNumber, ProductID, Quantity, SellingPrice
FROM dbo.Sales
WHERE InvoiceNumber = 'STG-INV-001';