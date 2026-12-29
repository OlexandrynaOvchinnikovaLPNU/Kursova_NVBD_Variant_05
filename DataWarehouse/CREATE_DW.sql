
USE master;
GO
IF DB_ID(N'ProjectsDW') IS NOT NULL
BEGIN
    ALTER DATABASE ProjectsDW SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE ProjectsDW;
END
GO
CREATE DATABASE ProjectsDW;
GO
ALTER DATABASE ProjectsDW SET RECOVERY SIMPLE;
GO
USE ProjectsDW;
GO
CREATE SCHEMA etl;
GO



CREATE TABLE dbo.DimDate (
    DateKey          INT           NOT NULL,          -- yyyymmdd
    FullDate         DATE          NOT NULL,
    CalendarYear     SMALLINT      NOT NULL,
    QuarterNumber    TINYINT       NOT NULL,
    QuarterName      NVARCHAR(10)  NOT NULL,          -- Q1..Q4
    QuarterYearName  NVARCHAR(20)  NOT NULL,          -- Q1 2024
    MonthNumber      TINYINT       NOT NULL,
    MonthName        NVARCHAR(20)  NOT NULL,
    YearMonth        INT           NOT NULL,          -- yyyymm
    YearMonthName    NVARCHAR(40)  NOT NULL,          -- Жовтень 2024
    DayOfMonth       TINYINT       NOT NULL,
    DayOfWeekNumber  TINYINT       NOT NULL,          -- 1 = понеділок
    DayOfWeekName    NVARCHAR(20)  NOT NULL,
    WeekOfYear       TINYINT       NOT NULL,          -- ISO
    IsWeekend        BIT           NOT NULL,
    IsHoliday        BIT           NOT NULL,
    IsWorkDay        BIT           NOT NULL,
    CONSTRAINT PK_DimDate PRIMARY KEY (DateKey),
    CONSTRAINT UQ_DimDate_FullDate UNIQUE (FullDate)
);


CREATE TABLE dbo.DimCustomer (
    CustomerKey     INT IDENTITY(1,1) NOT NULL,
    CustomerID      INT            NOT NULL,           -- бізнес-ключ
    CustomerName    NVARCHAR(200)  NOT NULL,
    CustomerType    NVARCHAR(20)   NOT NULL,
    Country         NVARCHAR(60)   NOT NULL,
    City            NVARCHAR(80)   NULL,
    Email           NVARCHAR(150)  NOT NULL,
    CustomerStatus  NVARCHAR(20)   NOT NULL,
    RegisteredDate  DATE           NOT NULL,
    LoadedAt        DATETIME2(0)   NOT NULL CONSTRAINT DF_DimCustomer_LoadedAt DEFAULT (SYSDATETIME()),
    UpdatedAt       DATETIME2(0)   NULL,
    CONSTRAINT PK_DimCustomer PRIMARY KEY (CustomerKey),
    CONSTRAINT UQ_DimCustomer_BK UNIQUE (CustomerID)
);


CREATE TABLE dbo.DimEmployee (
    EmployeeKey                INT IDENTITY(1,1) NOT NULL,
    SourceEmployeePositionID   INT            NOT NULL,
    EmployeeID                 INT            NOT NULL,    -- бізнес-ключ
    FullName                   NVARCHAR(150)  NOT NULL,
    Email                      NVARCHAR(150)  NOT NULL,
    AgeGroup                   NVARCHAR(20)   NOT NULL,    -- похідна: вікова категорія
    HireDate                   DATE           NOT NULL,
    TerminationDate            DATE           NULL,
    PositionID                 INT            NOT NULL,
    PositionName               NVARCHAR(100)  NOT NULL,
    MonthlySalary              DECIMAL(10,2)  NOT NULL,
    HourlyRate                 DECIMAL(8,2)   NOT NULL,
    ExperienceBand             NVARCHAR(20)   NOT NULL,    -- похідна: стаж на початок версії
    ValidFrom                  DATE           NOT NULL,
    ValidTo                    DATE           NOT NULL CONSTRAINT DF_DimEmployee_ValidTo DEFAULT ('9999-12-31'),
    IsCurrent                  BIT            NOT NULL,
    CONSTRAINT PK_DimEmployee PRIMARY KEY (EmployeeKey),
    CONSTRAINT UQ_DimEmployee_Version UNIQUE (SourceEmployeePositionID)
);


CREATE TABLE dbo.DimProject (
    ProjectKey            INT IDENTITY(1,1) NOT NULL,
    ProjectID             INT            NOT NULL,     -- бізнес-ключ
    ProjectCode           NVARCHAR(20)   NOT NULL,
    ProjectName           NVARCHAR(250)  NOT NULL,
    CategoryID            INT            NOT NULL,
    CategoryName          NVARCHAR(100)  NOT NULL,
    ManagerID             INT            NOT NULL,
    ManagerName           NVARCHAR(150)  NOT NULL,
    StartDate             DATE           NOT NULL,
    PlannedEndDate        DATE           NOT NULL,
    ActualEndDate         DATE           NULL,
    PlannedDurationDays   INT            NOT NULL,     -- похідна
    ProjectStatus         NVARCHAR(20)   NOT NULL,
    Priority              TINYINT        NOT NULL,
    PriorityName          NVARCHAR(30)   NOT NULL,     -- похідна: категоризація
    BudgetAmount          DECIMAL(14,2)  NOT NULL,
    LoadedAt              DATETIME2(0)   NOT NULL CONSTRAINT DF_DimProject_LoadedAt DEFAULT (SYSDATETIME()),
    UpdatedAt             DATETIME2(0)   NULL,
    CONSTRAINT PK_DimProject PRIMARY KEY (ProjectKey),
    CONSTRAINT UQ_DimProject_BK UNIQUE (ProjectID)
);

CREATE TABLE dbo.DimWorkType (
    WorkTypeKey   INT IDENTITY(1,1) NOT NULL,
    WorkTypeID    INT            NOT NULL,
    WorkTypeName  NVARCHAR(100)  NOT NULL,
    IsBillable    BIT            NOT NULL,
    CONSTRAINT PK_DimWorkType PRIMARY KEY (WorkTypeKey),
    CONSTRAINT UQ_DimWorkType_BK UNIQUE (WorkTypeID)
);

CREATE TABLE dbo.DimInvoiceStatus (
    InvoiceStatusKey  INT           NOT NULL,
    StatusCode        NVARCHAR(20)  NOT NULL,
    StatusName        NVARCHAR(50)  NOT NULL,
    IsOpen            BIT           NOT NULL,
    CONSTRAINT PK_DimInvoiceStatus PRIMARY KEY (InvoiceStatusKey),
    CONSTRAINT UQ_DimInvoiceStatus_Code UNIQUE (StatusCode)
);
INSERT dbo.DimInvoiceStatus (InvoiceStatusKey, StatusCode, StatusName, IsOpen) VALUES
 (1, N'Issued',        N'Виставлено',        1),
 (2, N'PartiallyPaid', N'Частково оплачено', 1),
 (3, N'Paid',          N'Оплачено',          0),
 (4, N'Overdue',       N'Прострочено',       1),
 (5, N'Cancelled',     N'Скасовано',         0);



CREATE TABLE dbo.FactWorkReport (
    ReportID       BIGINT        NOT NULL,                -- вироджений вимір / ключ джерела
    DateKey        INT           NOT NULL,
    ProjectKey     INT           NOT NULL,
    EmployeeKey    INT           NOT NULL,                -- версія SCD2 на дату звіту
    WorkTypeKey    INT           NOT NULL,
    HoursWorked    DECIMAL(4,2)  NOT NULL,
    BillableHours  DECIMAL(4,2)  NOT NULL,                -- похідна: HoursWorked * IsBillable
    HourlyRate     DECIMAL(8,2)  NOT NULL,
    LineCost       DECIMAL(12,2) NOT NULL,
    ApprovalStatus NVARCHAR(20)  NOT NULL,
    ExecutionLogID INT           NULL,
    CONSTRAINT PK_FactWorkReport PRIMARY KEY (ReportID),
    CONSTRAINT FK_FWR_Date     FOREIGN KEY (DateKey)     REFERENCES dbo.DimDate(DateKey),
    CONSTRAINT FK_FWR_Project  FOREIGN KEY (ProjectKey)  REFERENCES dbo.DimProject(ProjectKey),
    CONSTRAINT FK_FWR_Employee FOREIGN KEY (EmployeeKey) REFERENCES dbo.DimEmployee(EmployeeKey),
    CONSTRAINT FK_FWR_WorkType FOREIGN KEY (WorkTypeKey) REFERENCES dbo.DimWorkType(WorkTypeKey)
);


CREATE TABLE dbo.FactInvoice (
    InvoiceID        INT           NOT NULL,
    InvoiceNumber    NVARCHAR(30)  NOT NULL,
    IssueDateKey     INT           NOT NULL,              -- рольовий вимір "Дата виставлення"
    DueDateKey       INT           NOT NULL,              -- рольовий вимір "Термін оплати"
    ProjectKey       INT           NOT NULL,
    CustomerKey      INT           NOT NULL,
    InvoiceStatusKey INT           NOT NULL,
    Amount           DECIMAL(14,2) NOT NULL,
    PaidAmount       DECIMAL(14,2) NOT NULL,
    DebtAmount       DECIMAL(14,2) NOT NULL,              -- похідна: Amount - PaidAmount (0 для скасованих)
    ExecutionLogID   INT           NULL,
    CONSTRAINT PK_FactInvoice PRIMARY KEY (InvoiceID),
    CONSTRAINT FK_FI_IssueDate FOREIGN KEY (IssueDateKey)     REFERENCES dbo.DimDate(DateKey),
    CONSTRAINT FK_FI_DueDate   FOREIGN KEY (DueDateKey)       REFERENCES dbo.DimDate(DateKey),
    CONSTRAINT FK_FI_Project   FOREIGN KEY (ProjectKey)       REFERENCES dbo.DimProject(ProjectKey),
    CONSTRAINT FK_FI_Customer  FOREIGN KEY (CustomerKey)      REFERENCES dbo.DimCustomer(CustomerKey),
    CONSTRAINT FK_FI_Status    FOREIGN KEY (InvoiceStatusKey) REFERENCES dbo.DimInvoiceStatus(InvoiceStatusKey)
);


CREATE TABLE dbo.FactSalary (
    SalaryID       BIGINT        NOT NULL,
    MonthDateKey   INT           NOT NULL,                -- перше число місяця
    EmployeeKey    INT           NOT NULL,                -- версія SCD2 на кінець місяця
    BaseAmount     DECIMAL(12,2) NOT NULL,
    BonusAmount    DECIMAL(12,2) NOT NULL,
    GrossAmount    DECIMAL(12,2) NOT NULL,
    TaxAmount      DECIMAL(12,2) NOT NULL,
    NetAmount      DECIMAL(12,2) NOT NULL,
    HoursWorked    DECIMAL(6,2)  NOT NULL,
    PaymentStatus  NVARCHAR(20)  NOT NULL,
    ExecutionLogID INT           NULL,
    CONSTRAINT PK_FactSalary PRIMARY KEY (SalaryID),
    CONSTRAINT FK_FS_Month    FOREIGN KEY (MonthDateKey) REFERENCES dbo.DimDate(DateKey),
    CONSTRAINT FK_FS_Employee FOREIGN KEY (EmployeeKey)  REFERENCES dbo.DimEmployee(EmployeeKey)
);
GO


CREATE TABLE etl.PackageExecutionLog (
    ExecutionLogID INT IDENTITY(1,1) NOT NULL,
    PackageName    NVARCHAR(200)  NOT NULL,
    StartTime      DATETIME2(0)   NOT NULL,
    EndTime        DATETIME2(0)   NULL,
    Status         NVARCHAR(20)   NOT NULL,               -- Running / Success / Failed
    RowsLoaded     INT            NULL,
    RowsRejected   INT            NULL,
    ErrorMessage   NVARCHAR(MAX)  NULL,
    MachineName    NVARCHAR(128)  NULL,
    UserName       NVARCHAR(128)  NULL,
    CONSTRAINT PK_PackageExecutionLog PRIMARY KEY (ExecutionLogID),
    CONSTRAINT CK_PackageExecutionLog_Status CHECK (Status IN ('Running','Success','Failed'))
);

CREATE TABLE etl.RowCountAudit (
    AuditID        INT IDENTITY(1,1) NOT NULL,
    ExecutionLogID INT            NOT NULL,
    TableName      NVARCHAR(128)  NOT NULL,
    RowsRead       INT            NOT NULL,
    RowsInserted   INT            NOT NULL,
    RowsUpdated    INT            NOT NULL,
    RowsRejected   INT            NOT NULL,
    LoggedAt       DATETIME2(0)   NOT NULL CONSTRAINT DF_RowCountAudit_LoggedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_RowCountAudit PRIMARY KEY (AuditID),
    CONSTRAINT FK_RowCountAudit_Log FOREIGN KEY (ExecutionLogID) REFERENCES etl.PackageExecutionLog(ExecutionLogID)
);

CREATE TABLE etl.ErrorRows (
    ErrorRowID       BIGINT IDENTITY(1,1) NOT NULL,
    ExecutionLogID   INT            NULL,
    SourceTable      NVARCHAR(128)  NOT NULL,
    SourceKey        NVARCHAR(100)  NULL,
    ErrorType        NVARCHAR(100)  NOT NULL,
    ErrorDescription NVARCHAR(500)  NULL,
    RawData          NVARCHAR(MAX)  NULL,
    LoggedAt         DATETIME2(0)   NOT NULL CONSTRAINT DF_ErrorRows_LoggedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_ErrorRows PRIMARY KEY (ErrorRowID)
);

CREATE TABLE etl.LoadControl (
    TableName       NVARCHAR(128) NOT NULL,
    LastLoadedID    BIGINT        NOT NULL CONSTRAINT DF_LoadControl_ID DEFAULT (0),
    LastLoadedDate  DATE          NULL,
    LastRunTime     DATETIME2(0)  NULL,
    CONSTRAINT PK_LoadControl PRIMARY KEY (TableName)
);
INSERT etl.LoadControl (TableName, LastLoadedID) VALUES
 (N'DimCustomer', 0), (N'DimEmployee', 0), (N'DimProject', 0), (N'DimWorkType', 0),
 (N'FactWorkReport', 0), (N'FactInvoice', 0), (N'FactSalary', 0);

CREATE TABLE etl.Reconciliation (
    ReconciliationID INT IDENTITY(1,1) NOT NULL,
    ExecutionLogID   INT            NOT NULL,
    TableName        NVARCHAR(128)  NOT NULL,
    RowCnt           BIGINT         NOT NULL,
    SumHours         DECIMAL(18,2)  NULL,
    SumCost          DECIMAL(18,2)  NULL,
    MinHours         DECIMAL(4,2)   NULL,
    MaxHours         DECIMAL(4,2)   NULL,
    AvgHours         FLOAT          NULL,
    LoggedAt         DATETIME2(0)   NOT NULL CONSTRAINT DF_Reconciliation_LoggedAt DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_Reconciliation PRIMARY KEY (ReconciliationID),
    CONSTRAINT FK_Reconciliation_Log FOREIGN KEY (ExecutionLogID) REFERENCES etl.PackageExecutionLog(ExecutionLogID)
);
GO


CREATE OR ALTER PROCEDURE etl.usp_StartPackageLog
    @PackageName    NVARCHAR(200),
    @ExecutionLogID INT OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    INSERT etl.PackageExecutionLog (PackageName, StartTime, Status, MachineName, UserName)
    VALUES (@PackageName, SYSDATETIME(), 'Running', HOST_NAME(), SUSER_SNAME());
    SET @ExecutionLogID = SCOPE_IDENTITY();
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_EndPackageLog
    @ExecutionLogID INT,
    @Status         NVARCHAR(20),
    @RowsLoaded     INT = NULL,
    @RowsRejected   INT = NULL,
    @ErrorMessage   NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE etl.PackageExecutionLog
    SET EndTime = SYSDATETIME(), Status = @Status,
        RowsLoaded = ISNULL(@RowsLoaded, RowsLoaded),
        RowsRejected = ISNULL(@RowsRejected, RowsRejected),
       
        ErrorMessage = CASE WHEN ErrorMessage IS NULL OR ErrorMessage = N'' THEN NULLIF(@ErrorMessage, N'') ELSE ErrorMessage END
    WHERE ExecutionLogID = @ExecutionLogID;
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_LogRowCount
    @ExecutionLogID INT,
    @TableName      NVARCHAR(128),
    @RowsRead       INT,
    @RowsInserted   INT,
    @RowsUpdated    INT = 0,
    @RowsRejected   INT = 0
AS
BEGIN
    SET NOCOUNT ON;
    INSERT etl.RowCountAudit (ExecutionLogID, TableName, RowsRead, RowsInserted, RowsUpdated, RowsRejected)
    VALUES (@ExecutionLogID, @TableName, @RowsRead, @RowsInserted, @RowsUpdated, @RowsRejected);
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_LogError
    @ExecutionLogID   INT,
    @SourceTable      NVARCHAR(128),
    @SourceKey        NVARCHAR(100) = NULL,
    @ErrorType        NVARCHAR(100),
    @ErrorDescription NVARCHAR(500) = NULL,
    @RawData          NVARCHAR(MAX) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT etl.ErrorRows (ExecutionLogID, SourceTable, SourceKey, ErrorType, ErrorDescription, RawData)
    VALUES (@ExecutionLogID, @SourceTable, @SourceKey, @ErrorType, @ErrorDescription, @RawData);
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_GetLoadControl
    @TableName NVARCHAR(128)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT LastLoadedID, LastLoadedDate FROM etl.LoadControl WHERE TableName = @TableName;
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_UpdateLoadControl
    @TableName      NVARCHAR(128),
    @LastLoadedID   BIGINT,
    @LastLoadedDate DATE = NULL
AS
BEGIN
    SET NOCOUNT ON;
    UPDATE etl.LoadControl
    SET LastLoadedID = @LastLoadedID, LastLoadedDate = @LastLoadedDate, LastRunTime = SYSDATETIME()
    WHERE TableName = @TableName;
END;
GO

CREATE OR ALTER PROCEDURE etl.usp_ResetForFullLoad
AS
BEGIN
    SET NOCOUNT ON;
    TRUNCATE TABLE dbo.FactWorkReport;
    TRUNCATE TABLE dbo.FactInvoice;
    TRUNCATE TABLE dbo.FactSalary;
    UPDATE etl.LoadControl SET LastLoadedID = 0, LastLoadedDate = NULL, LastRunTime = NULL
    WHERE TableName IN (N'FactWorkReport', N'FactInvoice', N'FactSalary');
END;
GO

CREATE OR ALTER VIEW etl.vw_LastRunSummary
AS
SELECT l.ExecutionLogID, l.PackageName, l.StartTime, l.EndTime, l.Status,
       a.TableName, a.RowsRead, a.RowsInserted, a.RowsUpdated, a.RowsRejected
FROM etl.PackageExecutionLog l
LEFT JOIN etl.RowCountAudit a ON a.ExecutionLogID = l.ExecutionLogID;
GO
