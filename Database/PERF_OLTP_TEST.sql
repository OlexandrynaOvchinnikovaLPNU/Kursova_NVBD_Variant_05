USE ProjectsDB;
GO

DECLARE @sql NVARCHAR(MAX) = N'';
SELECT @sql += N'DROP INDEX ' + QUOTENAME(i.name) + N' ON ' + QUOTENAME(SCHEMA_NAME(t.schema_id)) + N'.' + QUOTENAME(t.name) + N';' + CHAR(10)
FROM sys.indexes i
JOIN sys.tables t ON t.object_id = i.object_id
WHERE i.name LIKE N'IX[_]%' AND i.is_primary_key = 0 AND i.is_unique_constraint = 0;
EXEC sys.sp_executesql @sql;
GO

CHECKPOINT;
DBCC DROPCLEANBUFFERS;
GO
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

-- Q1: витрати та години по проектах категорії за період
SELECT p.ProjectID, p.ProjectName, SUM(w.HoursWorked) AS Hours, SUM(w.LineCost) AS Cost
FROM dbo.Projects p JOIN dbo.WorkReports w ON w.ProjectID = p.ProjectID
WHERE p.CategoryID = 3 AND w.ReportDate >= '2025-01-01'
GROUP BY p.ProjectID, p.ProjectName;

-- Q2: завантаженість виконавців за квартал
SELECT w.EmployeeID, SUM(w.HoursWorked) AS Hours, COUNT(DISTINCT w.ProjectID) AS Projects
FROM dbo.WorkReports w
WHERE w.ReportDate BETWEEN '2026-04-01' AND '2026-06-30'
GROUP BY w.EmployeeID ORDER BY Hours DESC;

-- Q3: прострочені рахунки із замовниками
SELECT c.CustomerName, i.InvoiceNumber, i.Amount - i.PaidAmount AS Debt, i.DueDate
FROM dbo.Invoices i
JOIN dbo.Projects p ON p.ProjectID = i.ProjectID
JOIN dbo.Customers c ON c.CustomerID = p.CustomerID
WHERE i.InvoiceStatus = 'Overdue'
ORDER BY Debt DESC;

-- Q4: усі проекти та рахунки одного замовника
SELECT p.ProjectCode, p.ProjectStatus, i.InvoiceNumber, i.Amount
FROM dbo.Projects p LEFT JOIN dbo.Invoices i ON i.ProjectID = p.ProjectID
WHERE p.CustomerID = 1;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

GO

CHECKPOINT;
DBCC DROPCLEANBUFFERS;
GO
SET STATISTICS IO ON;
SET STATISTICS TIME ON;

-- Q1: витрати та години по проектах категорії за період
SELECT p.ProjectID, p.ProjectName, SUM(w.HoursWorked) AS Hours, SUM(w.LineCost) AS Cost
FROM dbo.Projects p JOIN dbo.WorkReports w ON w.ProjectID = p.ProjectID
WHERE p.CategoryID = 3 AND w.ReportDate >= '2025-01-01'
GROUP BY p.ProjectID, p.ProjectName;

-- Q2: завантаженість виконавців за квартал
SELECT w.EmployeeID, SUM(w.HoursWorked) AS Hours, COUNT(DISTINCT w.ProjectID) AS Projects
FROM dbo.WorkReports w
WHERE w.ReportDate BETWEEN '2026-04-01' AND '2026-06-30'
GROUP BY w.EmployeeID ORDER BY Hours DESC;

-- Q3: прострочені рахунки із замовниками
SELECT c.CustomerName, i.InvoiceNumber, i.Amount - i.PaidAmount AS Debt, i.DueDate
FROM dbo.Invoices i
JOIN dbo.Projects p ON p.ProjectID = i.ProjectID
JOIN dbo.Customers c ON c.CustomerID = p.CustomerID
WHERE i.InvoiceStatus = 'Overdue'
ORDER BY Debt DESC;

-- Q4: усі проекти та рахунки одного замовника
SELECT p.ProjectCode, p.ProjectStatus, i.InvoiceNumber, i.Amount
FROM dbo.Projects p LEFT JOIN dbo.Invoices i ON i.ProjectID = p.ProjectID
WHERE p.CustomerID = 1;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;

GO


SELECT OBJECT_NAME(i.object_id) AS TableName, i.name AS IndexName,
       CAST(SUM(s.used_page_count) * 8 / 1024.0 AS DECIMAL(10,1)) AS SizeMB
FROM sys.indexes i
JOIN sys.dm_db_partition_stats s ON s.object_id = i.object_id AND s.index_id = i.index_id
WHERE OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1
GROUP BY i.object_id, i.name
ORDER BY SizeMB DESC;
GO
