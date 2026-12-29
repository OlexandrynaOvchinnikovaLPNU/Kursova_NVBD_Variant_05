/* Крок 6: функції та збережені процедури. Запускати ПІСЛЯ генерації даних. */
USE ProjectsDB;
GO

/* Ставка виконавця на дату (за історією посад) */
CREATE OR ALTER FUNCTION dbo.fn_GetHourlyRate (@EmployeeID INT, @OnDate DATE)
RETURNS DECIMAL(8,2)
AS
BEGIN
    RETURN (
        SELECT TOP (1) HourlyRate
        FROM dbo.EmployeePositions
        WHERE EmployeeID = @EmployeeID
          AND ValidFrom <= @OnDate
          AND (ValidTo IS NULL OR ValidTo >= @OnDate)
        ORDER BY ValidFrom DESC);
END;
GO

/* Завантаженість виконавців за період (для звіту №4) */
CREATE OR ALTER FUNCTION dbo.fn_EmployeeWorkload (@DateFrom DATE, @DateTo DATE)
RETURNS TABLE
AS
RETURN
(
    SELECT  w.EmployeeID,
            SUM(w.HoursWorked)               AS TotalHours,
            COUNT(DISTINCT w.ProjectID)      AS ProjectsCount,
            COUNT(DISTINCT w.ReportDate)     AS WorkingDays,
            CAST(SUM(w.HoursWorked) / NULLIF(COUNT(DISTINCT w.ReportDate), 0) AS DECIMAL(6,2)) AS AvgHoursPerDay
    FROM dbo.WorkReports w
    WHERE w.ReportDate BETWEEN @DateFrom AND @DateTo
      AND w.ApprovalStatus = 'Approved'
    GROUP BY w.EmployeeID
);
GO

/* Додавання звіту про роботу зі ставкою за історією посад */
CREATE OR ALTER PROCEDURE dbo.usp_AddWorkReport
    @ProjectID   INT,
    @EmployeeID  INT,
    @WorkTypeID  INT,
    @ReportDate  DATE,
    @Hours       DECIMAL(4,2),
    @Description NVARCHAR(500) = NULL,
    @NewReportID BIGINT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Rate DECIMAL(8,2) = dbo.fn_GetHourlyRate(@EmployeeID, @ReportDate);
    IF @Rate IS NULL
        THROW 50010, N'Для виконавця немає чинної посади/ставки на цю дату.', 1;

    INSERT INTO dbo.WorkReports (ProjectID, EmployeeID, WorkTypeID, ReportDate, HoursWorked, HourlyRate, Description, ApprovalStatus)
    VALUES (@ProjectID, @EmployeeID, @WorkTypeID, @ReportDate, @Hours, @Rate, @Description, 'Pending');

    SET @NewReportID = SCOPE_IDENTITY();
END;
GO

/* Місячне нарахування зарплати: оклад за чинною посадою + доплата за понаднормові
   (> 168 год × ставка × 1.5); податок 19.5% (ПДФО 18% + військовий збір 1.5%). */
CREATE OR ALTER PROCEDURE dbo.usp_CalculateMonthlySalary
    @Year  SMALLINT,
    @Month TINYINT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @MonthStart DATE = DATEFROMPARTS(@Year, @Month, 1);
    DECLARE @MonthEnd   DATE = EOMONTH(@MonthStart);
    DECLARE @PayDate    DATE = DATEADD(DAY, 4, @MonthEnd);   -- 5-те число наступного місяця

    ;WITH H AS (
        SELECT EmployeeID, SUM(HoursWorked) AS Hrs
        FROM dbo.WorkReports
        WHERE ReportDate BETWEEN @MonthStart AND @MonthEnd AND ApprovalStatus = 'Approved'
        GROUP BY EmployeeID)
    INSERT INTO dbo.Salaries (EmployeeID, PositionID, PeriodYear, PeriodMonth, BaseAmount, BonusAmount,
                              HoursWorked, TaxAmount, PaymentDate, PaymentStatus)
    SELECT  ep.EmployeeID, ep.PositionID, @Year, @Month, ep.MonthlySalary, b.Bonus,
            ISNULL(h.Hrs, 0),
            CAST((ep.MonthlySalary + b.Bonus) * 0.195 AS DECIMAL(12,2)),
            @PayDate,
            CASE WHEN @PayDate < CAST(GETDATE() AS DATE) THEN 'Paid' ELSE 'Pending' END
    FROM dbo.EmployeePositions ep
    JOIN dbo.Employees e ON e.EmployeeID = ep.EmployeeID
    LEFT JOIN H h ON h.EmployeeID = ep.EmployeeID
    CROSS APPLY (SELECT CAST(CASE WHEN ISNULL(h.Hrs, 0) > 168
                                  THEN (h.Hrs - 168) * ep.HourlyRate * 1.5 ELSE 0 END AS DECIMAL(12,2)) AS Bonus) b
    WHERE ep.ValidFrom <= @MonthEnd AND (ep.ValidTo IS NULL OR ep.ValidTo >= @MonthEnd)
      AND e.HireDate <= @MonthEnd AND (e.TerminationDate IS NULL OR e.TerminationDate >= @MonthStart)
      AND NOT EXISTS (SELECT 1 FROM dbo.Salaries s
                      WHERE s.EmployeeID = ep.EmployeeID AND s.PeriodYear = @Year AND s.PeriodMonth = @Month);

    SELECT @@ROWCOUNT AS SalariesCreated;
END;
GO

/* Закриття проекту */
CREATE OR ALTER PROCEDURE dbo.usp_CloseProject
    @ProjectID INT,
    @EndDate   DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;

    IF NOT EXISTS (SELECT 1 FROM dbo.Projects WHERE ProjectID = @ProjectID)
        THROW 50020, N'Проект не знайдено.', 1;
    IF EXISTS (SELECT 1 FROM dbo.Projects WHERE ProjectID = @ProjectID AND ProjectStatus IN ('Completed','Cancelled'))
        THROW 50021, N'Проект уже закритий або скасований.', 1;

    SET @EndDate = ISNULL(@EndDate, CAST(GETDATE() AS DATE));

    BEGIN TRANSACTION;
        UPDATE dbo.Projects
        SET ProjectStatus = 'Completed', ActualEndDate = @EndDate
        WHERE ProjectID = @ProjectID;

        UPDATE dbo.ProjectAssignments
        SET AssignedTo = @EndDate
        WHERE ProjectID = @ProjectID AND AssignedTo IS NULL;
    COMMIT TRANSACTION;
END;
GO

/* Фінансове зведення по проекту (для звіту №5) */
CREATE OR ALTER PROCEDURE dbo.usp_ProjectFinancialSummary
    @ProjectID INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT  p.ProjectID, p.ProjectCode, p.ProjectName, p.Budget,
            ISNULL(w.Hours, 0)     AS LaborHours,
            ISNULL(w.Cost, 0)      AS LaborCost,
            ISNULL(i.Invoiced, 0)  AS Invoiced,
            ISNULL(i.Paid, 0)      AS Paid,
            ISNULL(i.Invoiced, 0) - ISNULL(w.Cost, 0)                            AS Margin,
            CAST(100.0 * ISNULL(w.Cost, 0) / NULLIF(p.Budget, 0) AS DECIMAL(7,2)) AS BudgetUsedPct
    FROM dbo.Projects p
    OUTER APPLY (SELECT SUM(HoursWorked) AS Hours, SUM(LineCost) AS Cost
                 FROM dbo.WorkReports WHERE ProjectID = p.ProjectID AND ApprovalStatus = 'Approved') w
    OUTER APPLY (SELECT SUM(Amount) AS Invoiced, SUM(PaidAmount) AS Paid
                 FROM dbo.Invoices WHERE ProjectID = p.ProjectID AND InvoiceStatus <> 'Cancelled') i
    WHERE p.ProjectID = @ProjectID;
END;
GO