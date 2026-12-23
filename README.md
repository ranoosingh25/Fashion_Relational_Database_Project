# Fashion Relational Database & SQL Analytics

**A SQL Server database project focused on relational database design, large-scale synthetic data generation, data cleaning, business analysis, and performance benchmarking.**

## Project Overview

This project develops a relational database solution for a fictional mid-sized fashion retailer operating 35 physical stores and one online sales channel.

The objective is to organize retail business data into a structured relational database and use SQL queries to analyze sales performance, product trends, returns, inventory levels, and store performance.

The project demonstrates practical SQL Server skills, including database design, normalization, primary and foreign key constraints, data generation, staging, data validation, analytical queries, stored procedures, views, triggers, indexing, and performance testing.

## Business Objectives

- Design a relational database with an organized eight-table schema.
- Apply relational database normalization principles up to Third Normal Form (3NF).
- Generate and manage more than one million synthetic sales records.
- Implement data staging, validation, cleaning, and error logging.
- Develop 20 SQL business analysis queries.
- Create reusable views, a stored procedure, and an audit trigger.
- Evaluate query performance before and after index creation.
- Validate data integrity and database consistency.

## Tools and Technologies

| Technology | Purpose |
|---|---|
| Microsoft SQL Server 2022 | Database management |
| SQL Server Management Studio (SSMS) | SQL development and execution |
| Transact-SQL (T-SQL) | Database design and analytics |
| GitHub | Version control and project documentation |
| Microsoft Word | Project documentation |

## Database Design

The final relational database contains eight tables:

| Table | Description |
|---|---|
| Products | Stores product and SKU information |
| Stores | Stores physical store and online channel details |
| Seasons | Stores retail season information |
| ProductSeasons | Maps products to their applicable seasons |
| Sales | Stores individual sales transactions |
| Returns | Stores returned quantities and return reasons |
| Inventory | Stores product inventory snapshots |
| ErrorLog | Records rejected staging rows and product price audit events |

The database uses primary keys, foreign keys, unique constraints, and appropriate relationships to maintain data integrity.

The ProductSeasons table uses a composite primary key consisting of ProductID and SeasonID.

## Dataset Summary

The project uses synthetically generated retail data.

| Data component | Final record count |
|---|---:|
| Products | 500 |
| Stores | 36 |
| Seasons | 10 |
| ProductSeasons | 5,000 |
| Sales | 1,200,001 |
| Returns | 24,000 |
| Inventory | 180,000 |
| ErrorLog | 8 |

The base data generator created 1,200,000 sales records. One additional valid staging record was loaded successfully, resulting in 1,200,001 total sales records.

## Data Cleaning and Validation

A staging process was implemented to demonstrate data quality management.

Key techniques include:

- TRY_CONVERT for data type conversion.
- Validation of incoming sales records.
- Identification of invalid and inconsistent records.
- Rejection logging with error reasons.
- Loading of valid staging records into the Sales table.

Four invalid staging records were rejected and logged, while one valid staging record was successfully inserted.

## SQL Business Analysis

The project includes 20 SQL business analysis queries covering:

- Overall sales KPIs.
- Sales revenue and quantity analysis.
- Return rate analysis.
- Product performance.
- Store performance.
- Seasonal sales analysis.
- Inventory analysis.
- Sell-through rate.
- Stock availability and stock cover.
- Product and store rankings.
- Business performance comparisons.

SQL concepts used include:

- INNER JOIN and LEFT JOIN
- Aggregate functions
- GROUP BY and HAVING
- Subqueries
- Common Table Expressions (CTEs)
- CASE expressions
- Window functions
- Date functions

## Views, Stored Procedure and Trigger

### Analytical Views

Three reusable views were implemented:

1. `vw_ProductSalesSummary` – summarizes sales quantity and revenue by product.
2. `vw_StoreSalesSummary` – summarizes transactions, units sold, and revenue by store.
3. `vw_MonthlySalesSummary` – summarizes sales performance by month.

### Stored Procedure

`sp_MonthlySalesReport`

Accepts a report year as a parameter and generates monthly transaction counts, units sold, and revenue.

The procedure was successfully executed for 2026.

### Audit Trigger

`trg_ProductPriceAudit`

An AFTER UPDATE trigger on the Products table detects product price changes and records audit information in the ErrorLog table.

## Performance Testing and Optimization

Three benchmark queries were evaluated before and after creating nonclustered indexes.

The following SQL Server tools were used:

- SET STATISTICS IO ON
- SET STATISTICS TIME ON
- Actual execution plans
- Three benchmark runs
- Median CPU time and logical read comparison

### Performance Results

| Benchmark | Before logical reads | After logical reads | Before CPU (ms) | After CPU (ms) |
|---|---:|---:|---:|---:|
| Q1 – Date-range store aggregation | 2,383 | 2,383 | 391 | 844 |
| Q2 – Product sales aggregation | 4,316 | 4,316 | 797 | 1,281 |
| Q3 – Store/date aggregation | 604 | 604 | 63 | 47 |

### Performance Observations

- Logical reads remained unchanged across all three benchmark queries.
- CPU time improved for Q3.
- CPU time increased for Q1 and Q2.
- The measurements do not demonstrate a consistent performance improvement from indexing.

Further query-plan analysis and optimization would be required to identify additional opportunities.

## Final Data Validation

Final validation was performed using SQL Server queries and DBCC CHECKDB.

The following results were verified:

- Seven orphan-record checks returned zero.
- Sales lines with excess returned quantities: zero.
- Sales outside their referenced season dates: zero.
- Sales reconciliation across the base table and related joins: 1,200,001 records in all four counts.
- DBCC CHECKDB: No issues found.

## Repository Structure

```text
Fashion_Relational_Database_Project/
│
├── SQL_Scripts/
│   ├── 01_Create_Database_and_Schema.sql
│   ├── 02_Generate_1_2M_Sales_and_Facts.sql
│   ├── 03_Staging_Cleaning_and_Error_Handling.sql
│   ├── 04_20_Business_Queries.sql
│   ├── 05_Views_Procedure_Trigger.sql
│   ├── 06_Performance_Benchmark.sql
│   ├── 07_Final_Validation.sql
│   └── 08_Optional_5x_Stretch_to_6M.sql
│
├── ERD/
│   └── Fashion_ERD.png
│
├── Documentation/
│   ├── Fashion_Relational_Database_Final_Report.docx
│   └── Evidence_Screenshots/
│
└── README.md
```

## Execution Order

To reproduce the core project, execute the SQL scripts in the following order:

1. `01_Create_Database_and_Schema.sql` – creates the database and relational schema.
2. `02_Generate_1_2M_Sales_and_Facts.sql` – generates synthetic sales and related data.
3. `03_Staging_Cleaning_and_Error_Handling.sql` – demonstrates staging, validation, and error handling.
4. `04_20_Business_Queries.sql` – executes the 20 business analysis queries.
5. `05_Views_Procedure_Trigger.sql` – creates and tests views, stored procedure, and trigger.
6. `06_Performance_Benchmark.sql` – performs before-and-after performance benchmarking.
7. `07_Final_Validation.sql` – performs final database validation.

**Important:** Execute the scripts in the intended order. The data-generation and staging scripts should not be rerun on an already populated database without understanding their effects.

## Optional Stretch Goal

An optional script, `08_Optional_5x_Stretch_to_6M.sql`, is provided for expanding the dataset to approximately 6 million sales records.

This optional stretch goal was not executed. The validated project dataset remains at 1,200,001 sales records.

## Project Outcomes

This project demonstrates practical experience in:

- Relational database design and normalization.
- SQL Server database development.
- Synthetic data generation and data cleaning.
- SQL-based business analysis.
- Reusable database objects.
- Data integrity and validation.
- Query performance measurement and indexing.
- Technical documentation and version control.

## Project Documentation

The `Documentation` folder contains the final project report and supporting evidence screenshots.

The `ERD` folder contains the exported database entity relationship diagram.

## Author

**Ranoo Suresh Singh**

B.Tech – Computer Science

**Project:** Fashion Relational Database & SQL Analytics

**Platform:** Microsoft SQL Server | SQL Server Management Studio
