USE ProjectsDB;
GO
SET NOCOUNT ON;

SELECT N'Projects (>= 5 000)'            AS Perevirka, COUNT_BIG(*) AS Rows, CASE WHEN COUNT_BIG(*) >= 5000   THEN N'OK' ELSE N'НЕДОСТАТНЬО' END AS Result FROM dbo.Projects UNION ALL
SELECT N'WorkReports (>= 500 000)',        COUNT_BIG(*), CASE WHEN COUNT_BIG(*) >= 500000 THEN N'OK' ELSE N'НЕДОСТАТНЬО' END FROM dbo.WorkReports UNION ALL
SELECT N'Customers - довідник (>= 100 000)', COUNT_BIG(*), CASE WHEN COUNT_BIG(*) >= 100000 THEN N'OK' ELSE N'НЕДОСТАТНЬО' END FROM dbo.Customers UNION ALL
SELECT N'Employees',                       COUNT_BIG(*), N'-' FROM dbo.Employees UNION ALL
SELECT N'Invoices',                        COUNT_BIG(*), N'-' FROM dbo.Invoices UNION ALL
SELECT N'Salaries (після GENERATE_SALARIES)', COUNT_BIG(*), N'-' FROM dbo.Salaries;


SELECT MIN(ReportDate) AS FirstReport, MAX(ReportDate) AS LastReport,
       DATEDIFF(YEAR, MIN(ReportDate), MAX(ReportDate)) AS Years
FROM dbo.WorkReports;


SELECT N'Звіти без призначення виконавця на проект' AS Perevirka, COUNT(*) AS Violations
FROM dbo.WorkReports w
WHERE NOT EXISTS (SELECT 1 FROM dbo.ProjectAssignments a
                  WHERE a.ProjectID = w.ProjectID AND a.EmployeeID = w.EmployeeID
                    AND w.ReportDate >= a.AssignedFrom AND (a.AssignedTo IS NULL OR w.ReportDate <= a.AssignedTo))
UNION ALL
SELECT N'Звіти до старту проекту', COUNT(*)
FROM dbo.WorkReports w JOIN dbo.Projects p ON p.ProjectID = w.ProjectID WHERE w.ReportDate < p.StartDate
UNION ALL
SELECT N'Звіти поза періодом роботи виконавця', COUNT(*)
FROM dbo.WorkReports w JOIN dbo.Employees e ON e.EmployeeID = w.EmployeeID
WHERE w.ReportDate < e.HireDate OR (e.TerminationDate IS NOT NULL AND w.ReportDate > e.TerminationDate)
UNION ALL
SELECT N'Виконавець-доба понад 16 годин', COUNT(*)
FROM (SELECT EmployeeID, ReportDate FROM dbo.WorkReports GROUP BY EmployeeID, ReportDate HAVING SUM(HoursWorked) > 16) x
UNION ALL
SELECT N'Перетин періодів посад', COUNT(*)
FROM dbo.EmployeePositions a JOIN dbo.EmployeePositions b
  ON a.EmployeeID = b.EmployeeID AND a.EmployeePositionID < b.EmployeePositionID
 AND a.ValidFrom <= ISNULL(b.ValidTo, '9999-12-31') AND b.ValidFrom <= ISNULL(a.ValidTo, '9999-12-31')
UNION ALL
SELECT N'Рахунки: статус не відповідає оплаті', COUNT(*)
FROM dbo.Invoices
WHERE (InvoiceStatus = 'Paid' AND PaidAmount < Amount)
   OR (InvoiceStatus = 'PartiallyPaid' AND (PaidAmount = 0 OR PaidAmount >= Amount))
UNION ALL
SELECT N'Проекти Completed без ActualEndDate', COUNT(*) FROM dbo.Projects WHERE ProjectStatus = 'Completed' AND ActualEndDate IS NULL;


SELECT ProjectStatus, COUNT(*) AS Projects, CAST(AVG(Budget) AS DECIMAL(14,0)) AS AvgBudget
FROM dbo.Projects GROUP BY ProjectStatus ORDER BY Projects DESC;

SELECT YEAR(ReportDate) AS Yr, COUNT_BIG(*) AS Reports, CAST(SUM(HoursWorked) AS DECIMAL(12,1)) AS Hours
FROM dbo.WorkReports GROUP BY YEAR(ReportDate) ORDER BY Yr;

SELECT c.CategoryName, COUNT(*) AS Projects, CAST(AVG(p.Budget) AS DECIMAL(14,0)) AS AvgBudget
FROM dbo.Projects p JOIN dbo.ProjectCategories c ON c.CategoryID = p.CategoryID
GROUP BY c.CategoryName ORDER BY Projects DESC;

SELECT CustomerStatus, COUNT(*) AS Customers FROM dbo.Customers GROUP BY CustomerStatus;

SELECT InvoiceStatus, COUNT(*) AS Invoices, CAST(SUM(Amount) AS DECIMAL(16,0)) AS TotalAmount
FROM dbo.Invoices GROUP BY InvoiceStatus ORDER BY Invoices DESC;

/* Вартість робіт проти бюджету (частка проектів з перевитратою — серед завершених) */
SELECT COUNT(*) AS CompletedProjects,
       SUM(CASE WHEN c.Cost > p.Budget THEN 1 ELSE 0 END) AS OverBudget
FROM dbo.Projects p
JOIN (SELECT ProjectID, SUM(LineCost) AS Cost FROM dbo.WorkReports WHERE ApprovalStatus = 'Approved' GROUP BY ProjectID) c
  ON c.ProjectID = p.ProjectID
WHERE p.ProjectStatus = 'Completed';


SET STATISTICS IO ON;
SET STATISTICS TIME ON;

-- Q1: витрати та години по проекту
SELECT p.ProjectID, p.ProjectName, SUM(w.HoursWorked) AS Hours, SUM(w.LineCost) AS Cost
FROM dbo.Projects p JOIN dbo.WorkReports w ON w.ProjectID = p.ProjectID
WHERE p.CategoryID = 3 AND w.ReportDate >= '2025-01-01'
GROUP BY p.ProjectID, p.ProjectName;

-- Q2: завантаженість виконавців за квартал
SELECT w.EmployeeID, SUM(w.HoursWorked) AS Hours, COUNT(DISTINCT w.ProjectID) AS Projects
FROM dbo.WorkReports w
WHERE w.ReportDate BETWEEN '2026-04-01' AND '2026-06-30'
GROUP BY w.EmployeeID ORDER BY Hours DESC;

-- Q3: прострочені рахунки з назвою замовника
SELECT c.CustomerName, i.InvoiceNumber, i.Amount - i.PaidAmount AS Debt, i.DueDate
FROM dbo.Invoices i
JOIN dbo.Projects p ON p.ProjectID = i.ProjectID
JOIN dbo.Customers c ON c.CustomerID = p.CustomerID
WHERE i.InvoiceStatus = 'Overdue'
ORDER BY Debt DESC;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO
