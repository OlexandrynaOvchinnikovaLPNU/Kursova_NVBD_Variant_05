USE ProjectsDB;
GO
SET NOCOUNT ON;

CREATE TABLE #R (TestNo INT, Rule_ NVARCHAR(160), Expected NVARCHAR(120), Actual NVARCHAR(400));

DECLARE @p INT, @e INT, @d DATE, @e2 INT;
SELECT TOP (1) @p = ProjectID, @e = EmployeeID, @d = AssignedFrom FROM dbo.ProjectAssignments ORDER BY AssignmentID;
SELECT TOP (1) @e2 = e.EmployeeID FROM dbo.Employees e
WHERE NOT EXISTS (SELECT 1 FROM dbo.ProjectAssignments a WHERE a.ProjectID = @p AND a.EmployeeID = e.EmployeeID)
ORDER BY e.EmployeeID;


BEGIN TRY
  BEGIN TRAN;
  INSERT dbo.WorkReports (ProjectID, EmployeeID, WorkTypeID, ReportDate, HoursWorked, HourlyRate)
  VALUES (@p, @e, 3, @d, 13, 500);
  ROLLBACK;
  INSERT #R VALUES (1, N'Звіт не більше 12 годин (БП-3)', N'Помилка CHECK', N'ПОМИЛКИ НЕ БУЛО');
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
  INSERT #R VALUES (1, N'Звіт не більше 12 годин (БП-3)', N'Помилка CHECK', ERROR_MESSAGE());
END CATCH;


BEGIN TRY
  BEGIN TRAN;
  INSERT dbo.Invoices (InvoiceNumber, ProjectID, IssueDate, DueDate, Amount, PaidAmount, PaidDate, InvoiceStatus)
  VALUES (N'INV-TEST-1', @p, '2026-01-01', '2026-01-31', 1000, 2000, NULL, 'Issued');
  ROLLBACK;
  INSERT #R VALUES (2, N'Сплачена сума не більша за суму рахунка (БП-6)', N'Помилка CHECK', N'ПОМИЛКИ НЕ БУЛО');
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
  INSERT #R VALUES (2, N'Сплачена сума не більша за суму рахунка (БП-6)', N'Помилка CHECK', ERROR_MESSAGE());
END CATCH;


BEGIN TRY
  BEGIN TRAN;
  INSERT dbo.Employees (FirstName, LastName, BirthDate, Email, HireDate)
  SELECT TOP (1) N'Тест', N'Тестовий', '1990-01-01', Email, '2020-01-01' FROM dbo.Employees;
  ROLLBACK;
  INSERT #R VALUES (3, N'Унікальність e-mail виконавця (БП-11)', N'Помилка UNIQUE', N'ПОМИЛКИ НЕ БУЛО');
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
  INSERT #R VALUES (3, N'Унікальність e-mail виконавця (БП-11)', N'Помилка UNIQUE', ERROR_MESSAGE());
END CATCH;


BEGIN TRY
  BEGIN TRAN;
  INSERT dbo.Projects (ProjectCode, ProjectName, CustomerID, CategoryID, ManagerID, StartDate, PlannedEndDate, Budget, ProjectStatus, Priority)
  VALUES (N'TEST-001', N'Тестовий проєкт', -1, 1, 1, '2026-01-01', '2026-06-01', 1000, 'Planned', 3);
  ROLLBACK;
  INSERT #R VALUES (4, N'Проєкт має існуючого замовника (зовнішній ключ)', N'Помилка FOREIGN KEY', N'ПОМИЛКИ НЕ БУЛО');
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
  INSERT #R VALUES (4, N'Проєкт має існуючого замовника (зовнішній ключ)', N'Помилка FOREIGN KEY', ERROR_MESSAGE());
END CATCH;


BEGIN TRY
  BEGIN TRAN;
  INSERT dbo.WorkReports (ProjectID, EmployeeID, WorkTypeID, ReportDate, HoursWorked, HourlyRate)
  VALUES (@p, @e2, 3, @d, 2, 500);
  ROLLBACK;
  INSERT #R VALUES (5, N'Звіт лише від призначеного виконавця (БП-1)', N'Помилка тригера 50001', N'ПОМИЛКИ НЕ БУЛО');
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
  INSERT #R VALUES (5, N'Звіт лише від призначеного виконавця (БП-1)', N'Помилка тригера 50001', ERROR_MESSAGE());
END CATCH;


BEGIN TRY
  BEGIN TRAN;
  INSERT dbo.WorkReports (ProjectID, EmployeeID, WorkTypeID, ReportDate, HoursWorked, HourlyRate)
  VALUES (@p, @e, 3, @d, 12, 500), (@p, @e, 5, @d, 12, 500);
  ROLLBACK;
  INSERT #R VALUES (6, N'Не більше 16 годин на добу на виконавця (БП-3)', N'Помилка тригера 50003', N'ПОМИЛКИ НЕ БУЛО');
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
  INSERT #R VALUES (6, N'Не більше 16 годин на добу на виконавця (БП-3)', N'Помилка тригера 50003', ERROR_MESSAGE());
END CATCH;


BEGIN TRY
  BEGIN TRAN;
  INSERT dbo.EmployeePositions (EmployeeID, PositionID, MonthlySalary, HourlyRate, ValidFrom, ValidTo)
  VALUES (@e, 2, 60000, 450, '2019-06-15', NULL);
  ROLLBACK;
  INSERT #R VALUES (7, N'Періоди посад не перетинаються (БП-4)', N'Помилка тригера 50004', N'ПОМИЛКИ НЕ БУЛО');
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
  INSERT #R VALUES (7, N'Періоди посад не перетинаються (БП-4)', N'Помилка тригера 50004', ERROR_MESSAGE());
END CATCH;


BEGIN TRY
  BEGIN TRAN;
  INSERT dbo.Projects (ProjectCode, ProjectName, CustomerID, CategoryID, ManagerID, StartDate, PlannedEndDate, ActualEndDate, Budget, ProjectStatus, Priority)
  VALUES (N'TEST-002', N'Тестовий проєкт', 1, 1, 1, '2026-01-01', '2026-06-01', NULL, 1000, 'Completed', 3);
  ROLLBACK;
  INSERT #R VALUES (8, N'Завершений проєкт має дату завершення (БП-7)', N'Помилка CHECK', N'ПОМИЛКИ НЕ БУЛО');
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
  INSERT #R VALUES (8, N'Завершений проєкт має дату завершення (БП-7)', N'Помилка CHECK', ERROR_MESSAGE());
END CATCH;


DECLARE @s NVARCHAR(20);
BEGIN TRY
  BEGIN TRAN;
  INSERT dbo.Invoices (InvoiceNumber, ProjectID, IssueDate, DueDate, Amount, PaidAmount, PaidDate, InvoiceStatus)
  VALUES (N'INV-TEST-2', @p, '2026-01-01', '2026-01-31', 1000, 1000, '2026-01-10', 'Issued');
  SELECT @s = InvoiceStatus FROM dbo.Invoices WHERE InvoiceNumber = N'INV-TEST-2';
  ROLLBACK;
  INSERT #R VALUES (9, N'Статус рахунка залежить від оплати (БП-6)', N'Статус Paid (було вказано Issued)', N'Статус після вставки: ' + ISNULL(@s, N'?'));
END TRY
BEGIN CATCH
  IF @@TRANCOUNT > 0 ROLLBACK;
  INSERT #R VALUES (9, N'Статус рахунка залежить від оплати (БП-6)', N'Статус Paid (було вказано Issued)', ERROR_MESSAGE());
END CATCH;

SELECT TestNo, Rule_ AS [Правило], Expected AS [Очікується], Actual AS [Фактичний результат] FROM #R ORDER BY TestNo;
DROP TABLE #R;
GO
