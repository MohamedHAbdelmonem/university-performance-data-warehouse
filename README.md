# University Performance Data Warehouse

A SQL Server data warehouse and SSIS pipeline built around the Open University Learning Analytics Dataset (OULAD), with a Power BI report for exploring student performance.

~~~text
data/         OULAD metadata and local source CSVs
notebooks/    Source data exploration notebook
power-bi/     Local Power BI report
sql/          Staging/core database and dimensional warehouse scripts
ssis/         Visual Studio solution and OULAD ETL package
~~~

## Run the pipeline

1. In SQL Server Management Studio, run [01-staging-and-core.sql](sql/01-staging-and-core.sql) on an isolated instance to create UniversityPerformanceDB and its staging, core and reject tables.
2. Use the seven CSVs in data/. For a fresh checkout, extract the data folder from the [original SSIS and Data archive](https://drive.google.com/file/d/1j9M_B7mz3KZsjkiTQSdd995bfyu8vyFE/view).
3. Open the [SSIS solution](ssis/Data%20Management%20Project.slnx) in a version of Visual Studio with the SQL Server Integration Services Projects extension and .slnx support. Repoint the seven flat-file connection managers to your extracted CSVs and update the SQL Server connection manager to your instance. Run the OULAD_ETL package and verify that rows reach the core tables.
4. Run [02-dimensional-warehouse.sql](sql/02-dimensional-warehouse.sql) to build and populate the DW tables. This script rebuilds the existing DW tables, so use it with a development database whose warehouse data can be regenerated.
5. Open DataManagement Project.pbix in Power BI Desktop. For a fresh checkout, [download the report](https://drive.google.com/file/d/1KQ0EqvWeGz9NT0ljb4wsv4PWKiyt569e/view) into power-bi/. Set its data source to your SQL Server instance and refresh.

The source CSVs and Power BI binary are local assets. See [OULAD.names](data/OULAD.names) for dataset metadata.
