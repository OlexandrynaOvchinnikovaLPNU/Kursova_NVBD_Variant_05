USE ProjectsDW;
GO
SET NOCOUNT ON;

SELECT N'WorkReports -> FactWorkReport' AS Perevirka,
       (SELECT COUNT_BIG(*) FROM ProjectsDB.dbo.WorkReports) AS Source,
       (SELECT COUNT_BIG(*) FROM dbo.FactWorkReport)         AS Warehouse,
       (SELECT COUNT_BIG(*) FROM etl.ErrorRows WHERE SourceTable = N'WorkReports') AS Rejected
UNION ALL SELECT N'Invoices -> FactInvoice',
       (SELECT COUNT_BIG(*) FROM ProjectsDB.dbo.Invoices), (SELECT COUNT_BIG(*) FROM dbo.FactInvoice),
       (SELECT COUNT_BIG(*) FROM etl.ErrorRows WHERE SourceTable = N'Invoices')
UNION ALL SELECT N'Salaries -> FactSalary',
       (SELECT COUNT_BIG(*) FROM ProjectsDB.dbo.Salaries), (SELECT COUNT_BIG(*) FROM dbo.FactSalary),
       (SELECT COUNT_BIG(*) FROM etl.ErrorRows WHERE SourceTable = N'Salaries')
UNION ALL SELECT N'Customers -> DimCustomer',
       (SELECT COUNT_BIG(*) FROM ProjectsDB.dbo.Customers), (SELECT COUNT_BIG(*) FROM dbo.DimCustomer),
       (SELECT COUNT_BIG(*) FROM etl.ErrorRows WHERE SourceTable = N'Customers')
UNION ALL SELECT N'Projects -> DimProject',
       (SELECT COUNT_BIG(*) FROM ProjectsDB.dbo.Projects), (SELECT COUNT_BIG(*) FROM dbo.DimProject), 0
UNION ALL SELECT N'EmployeePositions -> DimEmployee',
       (SELECT COUNT_BIG(*) FROM ProjectsDB.dbo.EmployeePositions), (SELECT COUNT_BIG(*) FROM dbo.DimEmployee), 0;

SELECT (SELECT SUM(HoursWorked) FROM ProjectsDB.dbo.WorkReports) AS SourceHours,
       (SELECT SUM(HoursWorked) FROM dbo.FactWorkReport)         AS DwHours,
       (SELECT SUM(LineCost)    FROM ProjectsDB.dbo.WorkReports) AS SourceCost,
       (SELECT SUM(LineCost)    FROM dbo.FactWorkReport)         AS DwCost;

SELECT COUNT(*) AS EmployeesWithWrongCurrentCount
FROM (SELECT EmployeeID FROM dbo.DimEmployee GROUP BY EmployeeID HAVING SUM(CAST(IsCurrent AS INT)) <> 1) x;

SELECT COUNT(*) AS OverlappingVersions
FROM dbo.DimEmployee a JOIN dbo.DimEmployee b
  ON a.EmployeeID = b.EmployeeID AND a.EmployeeKey < b.EmployeeKey
 AND a.ValidFrom <= b.ValidTo AND b.ValidFrom <= a.ValidTo;

SELECT COUNT(*) AS WrongEmployeeVersion
FROM dbo.FactWorkReport f
JOIN dbo.DimDate d     ON d.DateKey = f.DateKey
JOIN dbo.DimEmployee e ON e.EmployeeKey = f.EmployeeKey
WHERE d.FullDate < e.ValidFrom OR d.FullDate > e.ValidTo;

SELECT TOP (30) * FROM etl.vw_LastRunSummary ORDER BY ExecutionLogID DESC;
SELECT TOP (10) * FROM etl.Reconciliation ORDER BY ReconciliationID DESC;
SELECT ErrorType, COUNT(*) AS Cnt FROM etl.ErrorRows GROUP BY ErrorType;
GO
