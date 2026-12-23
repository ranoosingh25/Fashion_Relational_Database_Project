/*
PROJECT: Fashion Relational Database & SQL Analytics
PLATFORM: Microsoft SQL Server 2017+ (recommended)
PURPOSE: Fresh-build schema, normalized dimensions, constraints and seed data.

IMPORTANT:
1. Run this file on a test SQL Server instance.
2. It creates the database only if it does not already exist.
3. It does not drop or overwrite an existing database.
4. The design has 6 business tables plus 2 operational logging tables (8 total):
   Products, Stores, Seasons, Sales, Returns, Inventory, ErrorLog, ProductAuditLog.
5. Product SKUs are reused across seasons through ProductID + SeasonID in fact tables.
*/

IF DB_ID(N'Fashion_Relational_Database_Resubmission') IS NULL
    EXEC(N'CREATE DATABASE Fashion_Relational_Database_Resubmission;');
GO

USE Fashion_Relational_Database_Resubmission;
GO

/* Fresh-build safety: this script is intended for a new/empty project database.
   It stops rather than silently deleting existing project data. */
IF OBJECT_ID(N'dbo.Products', N'U') IS NOT NULL
BEGIN
    THROW 50001, 'Products already exists. Use a new/empty database or back up and reset intentionally.', 1;
END;
GO

CREATE TABLE dbo.Products
(
    ProductID       INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Products PRIMARY KEY,
    SKU             VARCHAR(30) NOT NULL,
    ProductName     VARCHAR(120) NOT NULL,
    Category        VARCHAR(50) NOT NULL,
    Brand           VARCHAR(80) NOT NULL,
    ListPrice       DECIMAL(10,2) NOT NULL,
    CreatedAt       DATETIME2(0) NOT NULL CONSTRAINT DF_Products_CreatedAt DEFAULT SYSUTCDATETIME(),
    CONSTRAINT UQ_Products_SKU UNIQUE (SKU),
    CONSTRAINT CK_Products_ListPrice CHECK (ListPrice > 0)
);
GO

CREATE TABLE dbo.Stores
(
    StoreID         INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Stores PRIMARY KEY,
    StoreCode       VARCHAR(20) NOT NULL,
    StoreName       VARCHAR(100) NOT NULL,
    City            VARCHAR(60) NOT NULL,
    StateName       VARCHAR(60) NOT NULL,
    Channel         VARCHAR(10) NOT NULL,
    IsActive        BIT NOT NULL CONSTRAINT DF_Stores_IsActive DEFAULT (1),
    CONSTRAINT UQ_Stores_StoreCode UNIQUE (StoreCode),
    CONSTRAINT CK_Stores_Channel CHECK (Channel IN ('Offline','Online'))
);
GO

CREATE TABLE dbo.Seasons
(
    SeasonID        INT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Seasons PRIMARY KEY,
    SeasonName      VARCHAR(40) NOT NULL,
    SeasonYear      SMALLINT NOT NULL,
    StartDate       DATE NOT NULL,
    EndDate         DATE NOT NULL,
    CONSTRAINT UQ_Seasons_Name_Year UNIQUE (SeasonName, SeasonYear),
    CONSTRAINT CK_Seasons_Year CHECK (SeasonYear BETWEEN 2020 AND 2100),
    CONSTRAINT CK_Seasons_DateRange CHECK (EndDate >= StartDate)
);
GO

CREATE TABLE dbo.Sales
(
    SaleID          BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Sales PRIMARY KEY,
    InvoiceNumber   VARCHAR(40) NOT NULL,
    InvoiceLineNo   SMALLINT NOT NULL,
    ProductID       INT NOT NULL,
    StoreID         INT NOT NULL,
    SeasonID        INT NOT NULL,
    SaleDate        DATE NOT NULL,
    Quantity        SMALLINT NOT NULL,
    SellingPrice    DECIMAL(10,2) NOT NULL,
    CONSTRAINT FK_Sales_Products FOREIGN KEY (ProductID) REFERENCES dbo.Products(ProductID),
    CONSTRAINT FK_Sales_Stores FOREIGN KEY (StoreID) REFERENCES dbo.Stores(StoreID),
    CONSTRAINT FK_Sales_Seasons FOREIGN KEY (SeasonID) REFERENCES dbo.Seasons(SeasonID),
    CONSTRAINT UQ_Sales_InvoiceLine UNIQUE (InvoiceNumber, InvoiceLineNo),
    CONSTRAINT CK_Sales_Quantity CHECK (Quantity > 0),
    CONSTRAINT CK_Sales_SellingPrice CHECK (SellingPrice > 0)
);
GO

CREATE TABLE dbo.Returns
(
    ReturnID        BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Returns PRIMARY KEY,
    SaleID          BIGINT NOT NULL,
    ReturnDate      DATE NOT NULL,
    ReturnQuantity  SMALLINT NOT NULL,
    Reason          VARCHAR(100) NOT NULL,
    CONSTRAINT FK_Returns_Sales FOREIGN KEY (SaleID) REFERENCES dbo.Sales(SaleID),
    CONSTRAINT CK_Returns_Quantity CHECK (ReturnQuantity > 0),
    CONSTRAINT CK_Returns_Reason CHECK (LEN(LTRIM(RTRIM(Reason))) > 0)
);
GO

CREATE TABLE dbo.Inventory
(
    InventoryID     BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_Inventory PRIMARY KEY,
    ProductID       INT NOT NULL,
    StoreID         INT NOT NULL,
    SeasonID        INT NOT NULL,
    SnapshotDate    DATE NOT NULL,
    StockQuantity   INT NOT NULL,
    CONSTRAINT FK_Inventory_Products FOREIGN KEY (ProductID) REFERENCES dbo.Products(ProductID),
    CONSTRAINT FK_Inventory_Stores FOREIGN KEY (StoreID) REFERENCES dbo.Stores(StoreID),
    CONSTRAINT FK_Inventory_Seasons FOREIGN KEY (SeasonID) REFERENCES dbo.Seasons(SeasonID),
    CONSTRAINT UQ_Inventory_Snapshot UNIQUE (ProductID, StoreID, SeasonID, SnapshotDate),
    CONSTRAINT CK_Inventory_Stock CHECK (StockQuantity >= 0)
);
GO

CREATE TABLE dbo.ErrorLog
(
    ErrorID         BIGINT IDENTITY(1,1) NOT NULL CONSTRAINT PK_ErrorLog PRIMARY KEY,
    SourceTable     SYSNAME NOT NULL,
    SourceRecordID  VARCHAR(100) NULL,
    ErrorReason     VARCHAR(500) NOT NULL,
    RejectedData    NVARCHAR(MAX) NULL,
    RejectedAt      DATETIME2(0) NOT NULL CONSTRAINT DF_ErrorLog_RejectedAt DEFAULT SYSUTCDATETIME()
);
GO

CREATE TABLE dbo.ProductSeasons
(
    ProductID INT NOT NULL,
    SeasonID INT NOT NULL,

    CONSTRAINT PK_ProductSeasons
        PRIMARY KEY (ProductID, SeasonID),

    CONSTRAINT FK_ProductSeasons_Products
        FOREIGN KEY (ProductID)
        REFERENCES dbo.Products(ProductID),

    CONSTRAINT FK_ProductSeasons_Seasons
        FOREIGN KEY (SeasonID)
        REFERENCES dbo.Seasons(SeasonID)
);
GO

/* Seed 500 distinct SKUs. Values are deterministic synthetic data. */
;WITH N AS
(
    SELECT TOP (500)
        ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a
    CROSS JOIN sys.all_objects b
)
INSERT dbo.Products (SKU, ProductName, Category, Brand, ListPrice)
SELECT
    CONCAT('SKU', RIGHT(CONCAT('000000', n), 6)),
    CONCAT(
        CASE n % 8
            WHEN 0 THEN 'Cotton Shirt'
            WHEN 1 THEN 'Everyday Kurti'
            WHEN 2 THEN 'Denim Jeans'
            WHEN 3 THEN 'Fashion Handbag'
            WHEN 4 THEN 'Summer Dress'
            WHEN 5 THEN 'Casual T-Shirt'
            WHEN 6 THEN 'Formal Trousers'
            ELSE 'Ethnic Wear'
        END,
        ' ',
        n
    ),
    CASE n % 5
        WHEN 0 THEN 'Men'
        WHEN 1 THEN 'Women'
        WHEN 2 THEN 'Accessories'
        WHEN 3 THEN 'Kids'
        ELSE 'Unisex'
    END,
    CONCAT('Brand ', ((n - 1) % 12) + 1),
    CAST(250.00 + ((n * 37) % 475000) / 100.0 AS DECIMAL(10,2))
FROM N;
GO

/* 35 physical stores plus one online channel. */
INSERT dbo.Stores (StoreCode, StoreName, City, StateName, Channel)
VALUES
('ST001','Sitabuldi Store','Nagpur','Maharashtra','Offline'),
('ST002','Dharampeth Store','Nagpur','Maharashtra','Offline'),
('ST003','Sadar Store','Nagpur','Maharashtra','Offline'),
('ST004','Manish Nagar Store','Nagpur','Maharashtra','Offline'),
('ST005','Wardha Road Store','Nagpur','Maharashtra','Offline'),
('ST006','Civil Lines Store','Nagpur','Maharashtra','Offline'),
('ST007','Hingna Store','Nagpur','Maharashtra','Offline'),
('ST008','Kamptee Store','Nagpur','Maharashtra','Offline'),
('ST009','Amravati Store','Amravati','Maharashtra','Offline'),
('ST010','Wardha Store','Wardha','Maharashtra','Offline'),
('ST011','Akola Store','Akola','Maharashtra','Offline'),
('ST012','Yavatmal Store','Yavatmal','Maharashtra','Offline'),
('ST013','Chandrapur Store','Chandrapur','Maharashtra','Offline'),
('ST014','Bhandara Store','Bhandara','Maharashtra','Offline'),
('ST015','Gondia Store','Gondia','Maharashtra','Offline'),
('ST016','Pune FC Road Store','Pune','Maharashtra','Offline'),
('ST017','Pune Hinjewadi Store','Pune','Maharashtra','Offline'),
('ST018','Mumbai Andheri Store','Mumbai','Maharashtra','Offline'),
('ST019','Mumbai Dadar Store','Mumbai','Maharashtra','Offline'),
('ST020','Thane Store','Thane','Maharashtra','Offline'),
('ST021','Nashik Store','Nashik','Maharashtra','Offline'),
('ST022','Aurangabad Store','Chhatrapati Sambhajinagar','Maharashtra','Offline'),
('ST023','Kolhapur Store','Kolhapur','Maharashtra','Offline'),
('ST024','Solapur Store','Solapur','Maharashtra','Offline'),
('ST025','Jalgaon Store','Jalgaon','Maharashtra','Offline'),
('ST026','Nanded Store','Nanded','Maharashtra','Offline'),
('ST027','Latur Store','Latur','Maharashtra','Offline'),
('ST028','Sangli Store','Sangli','Maharashtra','Offline'),
('ST029','Satara Store','Satara','Maharashtra','Offline'),
('ST030','Ahmednagar Store','Ahilyanagar','Maharashtra','Offline'),
('ST031','Ratnagiri Store','Ratnagiri','Maharashtra','Offline'),
('ST032','Panvel Store','Panvel','Maharashtra','Offline'),
('ST033','Kalyan Store','Kalyan','Maharashtra','Offline'),
('ST034','Vasai Store','Vasai','Maharashtra','Offline'),
('ST035','Navi Mumbai Store','Navi Mumbai','Maharashtra','Offline'),
('ON001','Official Online Store','Online','India','Online');
GO

/* Five retail seasons per year, for two complete years. */
INSERT dbo.Seasons (SeasonName, SeasonYear, StartDate, EndDate)
VALUES
('Winter',2025,'2025-01-01','2025-02-28'),
('Summer',2025,'2025-03-01','2025-05-31'),
('Monsoon',2025,'2025-06-01','2025-09-30'),
('Diwali',2025,'2025-10-01','2025-11-30'),
('End of Season Sale',2025,'2025-12-01','2025-12-31'),
('Winter',2026,'2026-01-01','2026-02-28'),
('Summer',2026,'2026-03-01','2026-05-31'),
('Monsoon',2026,'2026-06-01','2026-09-30'),
('Diwali',2026,'2026-10-01','2026-11-30'),
('End of Season Sale',2026,'2026-12-01','2026-12-31');
GO

/* Initial dimension counts. */
SELECT 'Products' AS TableName, COUNT_BIG(*) AS RowsLoaded FROM dbo.Products
UNION ALL SELECT 'Stores', COUNT_BIG(*) FROM dbo.Stores
UNION ALL SELECT 'Seasons', COUNT_BIG(*) FROM dbo.Seasons;
GO

