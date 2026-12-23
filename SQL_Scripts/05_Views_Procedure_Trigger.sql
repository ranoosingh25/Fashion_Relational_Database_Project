/* REPORTING OBJECTS: views, monthly procedure, product-price audit trigger */
USE Fashion_Relational_Database_Resubmission;
GO

CREATE OR ALTER VIEW dbo.vw_ProductSalesSummary
AS
SELECT p.ProductID, p.SKU, p.ProductName, p.Category,
       SUM(CONVERT(BIGINT,s.Quantity)) AS UnitsSold,
       SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice) AS Revenue
FROM dbo.Products p
LEFT JOIN dbo.Sales s ON s.ProductID = p.ProductID
GROUP BY p.ProductID, p.SKU, p.ProductName, p.Category;
GO

CREATE OR ALTER VIEW dbo.vw_StoreSalesSummary
AS
SELECT st.StoreID, st.StoreCode, st.StoreName, st.City, st.Channel,
       COUNT_BIG(s.SaleID) AS SalesLines,
       COALESCE(SUM(CONVERT(BIGINT,s.Quantity)),0) AS UnitsSold,
       COALESCE(SUM(CONVERT(DECIMAL(19,2),s.Quantity) * s.SellingPrice),0) AS Revenue
FROM dbo.Stores st
LEFT JOIN dbo.Sales s ON s.StoreID = st.StoreID
GROUP BY st.StoreID, st.StoreCode, st.StoreName, st.City, st.Channel;
GO

CREATE OR ALTER VIEW dbo.vw_MonthlySalesSummary
AS
SELECT DATEFROMPARTS(YEAR(SaleDate),MONTH(SaleDate),1) AS MonthStart,
       COUNT_BIG(*) AS SalesLines,
       SUM(CONVERT(BIGINT,Quantity)) AS UnitsSold,
       SUM(CONVERT(DECIMAL(19,2),Quantity) * SellingPrice) AS Revenue
FROM dbo.Sales
GROUP BY DATEFROMPARTS(YEAR(SaleDate),MONTH(SaleDate),1);
GO

CREATE OR ALTER PROCEDURE dbo.sp_MonthlySalesReport
    @ReportYear SMALLINT
AS
BEGIN
    SET NOCOUNT ON;

    SELECT YEAR(SaleDate) AS SalesYear,
           MONTH(SaleDate) AS SalesMonth,
           COUNT_BIG(*) AS SalesLines,
           SUM(CONVERT(BIGINT,Quantity)) AS UnitsSold,
           SUM(CONVERT(DECIMAL(19,2),Quantity) * SellingPrice) AS Revenue
    FROM dbo.Sales
    WHERE SaleDate >= DATEFROMPARTS(@ReportYear,1,1)
      AND SaleDate < DATEFROMPARTS(@ReportYear + 1,1,1)
    GROUP BY YEAR(SaleDate), MONTH(SaleDate)
    ORDER BY SalesMonth;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_ProductPriceAudit
ON dbo.Products
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    INSERT INTO dbo.ErrorLog
    (
        SourceTable,
        SourceRecordID,
        ErrorReason,
        RejectedData
    )
    SELECT
        'Products',
        CONVERT(VARCHAR(100), i.ProductID),
        'PRICE_UPDATE',
        CONCAT(
            'OldPrice=', CONVERT(VARCHAR(30), d.ListPrice),
            '; NewPrice=', CONVERT(VARCHAR(30), i.ListPrice)
        )
    FROM inserted i
    INNER JOIN deleted d
        ON d.ProductID = i.ProductID
    WHERE i.ListPrice <> d.ListPrice;
END;
GO

/* Test the trigger and restore the original price */
DECLARE @OriginalPrice DECIMAL(10,2);

SELECT @OriginalPrice = ListPrice
FROM dbo.Products
WHERE ProductID = 1;

IF @OriginalPrice IS NOT NULL
BEGIN
    UPDATE dbo.Products
    SET ListPrice = @OriginalPrice + 1.00
    WHERE ProductID = 1;

    UPDATE dbo.Products
    SET ListPrice = @OriginalPrice
    WHERE ProductID = 1;
END;

SELECT TOP (10) *
FROM dbo.ErrorLog
WHERE SourceTable = 'Products'
  AND SourceRecordID = '1'
ORDER BY ErrorID DESC;
GO