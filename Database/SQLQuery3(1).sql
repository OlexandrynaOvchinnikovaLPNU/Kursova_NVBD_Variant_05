/* Крок 5: тригери складних бізнес-правил.
   Запускати ПІСЛЯ генерації даних. */
USE ProjectsDB;
GO

/* БП-1: звіт про роботу можливий лише для призначеного на проект виконавця,
         не раніше старту проекту, не для скасованого проекту,
         сумарно не більше 16 год на добу на виконавця. */
CREATE OR ALTER TRIGGER dbo.trg_WorkReports_Validate
ON dbo.WorkReports
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1 FROM inserted i
        WHERE NOT EXISTS (
            SELECT 1 FROM dbo.ProjectAssignments a
            WHERE a.ProjectID = i.ProjectID AND a.EmployeeID = i.EmployeeID
              AND i.ReportDate >= a.AssignedFrom
              AND (a.AssignedTo IS NULL OR i.ReportDate <= a.AssignedTo)))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50001, N'Виконавець не призначений на проект на дату звіту.', 1;
    END

    IF EXISTS (
        SELECT 1 FROM inserted i
        JOIN dbo.Projects p ON p.ProjectID = i.ProjectID
        WHERE i.ReportDate < p.StartDate OR p.ProjectStatus = 'Cancelled')
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50002, N'Звіт раніше старту проекту або проект скасовано.', 1;
    END

    IF EXISTS (
        SELECT 1
        FROM dbo.WorkReports w
        JOIN (SELECT DISTINCT EmployeeID, ReportDate FROM inserted) i
          ON i.EmployeeID = w.EmployeeID AND i.ReportDate = w.ReportDate
        GROUP BY w.EmployeeID, w.ReportDate
        HAVING SUM(w.HoursWorked) > 16)
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50003, N'Сумарно понад 16 годин на добу для одного виконавця.', 1;
    END
END;
GO

/* БП-2: періоди посад одного виконавця не можуть перетинатися. */
CREATE OR ALTER TRIGGER dbo.trg_EmployeePositions_NoOverlap
ON dbo.EmployeePositions
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1
        FROM inserted i
        JOIN dbo.EmployeePositions a
          ON a.EmployeeID = i.EmployeeID
         AND a.EmployeePositionID <> i.EmployeePositionID
        WHERE i.ValidFrom <= ISNULL(a.ValidTo, '9999-12-31')
          AND a.ValidFrom <= ISNULL(i.ValidTo, '9999-12-31'))
    BEGIN
        ROLLBACK TRANSACTION;
        THROW 50004, N'Періоди посад виконавця перетинаються.', 1;
    END
END;
GO

/* БП-3: статус рахунка автоматично залежить від сплаченої суми і терміну. */
CREATE OR ALTER TRIGGER dbo.trg_Invoices_SetStatus
ON dbo.Invoices
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE inv
    SET InvoiceStatus = CASE
            WHEN inv.InvoiceStatus = 'Cancelled'                  THEN 'Cancelled'
            WHEN inv.PaidAmount >= inv.Amount                     THEN 'Paid'
            WHEN inv.PaidAmount > 0                               THEN 'PartiallyPaid'
            WHEN inv.DueDate < CAST(GETDATE() AS DATE)            THEN 'Overdue'
            ELSE 'Issued' END
    FROM dbo.Invoices inv
    JOIN inserted i ON i.InvoiceID = inv.InvoiceID;
END;
GO