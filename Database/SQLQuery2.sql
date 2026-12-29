/* Крок 2: таблиці (3НФ) */
USE ProjectsDB;
GO

/* ---------- Довідники ---------- */
CREATE TABLE dbo.ProjectCategories (
    CategoryID      INT IDENTITY(1,1) NOT NULL,
    CategoryName    NVARCHAR(100)     NOT NULL,
    Description     NVARCHAR(300)     NULL,
    CONSTRAINT PK_ProjectCategories PRIMARY KEY (CategoryID)
);

CREATE TABLE dbo.WorkTypes (
    WorkTypeID      INT IDENTITY(1,1) NOT NULL,
    WorkTypeName    NVARCHAR(100)     NOT NULL,
    IsBillable      BIT               NOT NULL CONSTRAINT DF_WorkTypes_IsBillable DEFAULT (1),
    CONSTRAINT PK_WorkTypes PRIMARY KEY (WorkTypeID)
);

CREATE TABLE dbo.Positions (
    PositionID       INT IDENTITY(1,1) NOT NULL,
    PositionName     NVARCHAR(100)     NOT NULL,
    MinMonthlySalary DECIMAL(10,2)     NOT NULL,
    MaxMonthlySalary DECIMAL(10,2)     NOT NULL,
    CONSTRAINT PK_Positions PRIMARY KEY (PositionID)
);

/* ---------- Замовники (довідникова таблиця, >= 100 000 записів) ---------- */
CREATE TABLE dbo.Customers (
    CustomerID      INT IDENTITY(1,1) NOT NULL,
    CustomerName    NVARCHAR(200)     NOT NULL,
    CustomerType    NVARCHAR(20)      NOT NULL,   -- Company / Individual / Government
    Country         NVARCHAR(60)      NOT NULL CONSTRAINT DF_Customers_Country DEFAULT (N'Україна'),
    City            NVARCHAR(80)      NULL,
    Email           NVARCHAR(150)     NOT NULL,
    Phone           NVARCHAR(30)      NULL,
    CustomerStatus  NVARCHAR(20)      NOT NULL CONSTRAINT DF_Customers_Status DEFAULT ('Prospect'), -- Prospect / Active / Inactive
    RegisteredDate  DATE              NOT NULL,
    CONSTRAINT PK_Customers PRIMARY KEY (CustomerID)
);

/* ---------- Виконавці ---------- */
CREATE TABLE dbo.Employees (
    EmployeeID      INT IDENTITY(1,1) NOT NULL,
    FirstName       NVARCHAR(60)      NOT NULL,
    LastName        NVARCHAR(80)      NOT NULL,
    BirthDate       DATE              NOT NULL,
    Email           NVARCHAR(150)     NOT NULL,
    Phone           NVARCHAR(30)      NULL,
    HireDate        DATE              NOT NULL,
    TerminationDate DATE              NULL,
    CONSTRAINT PK_Employees PRIMARY KEY (EmployeeID)
);

/* Історія посад виконавця (джерело для SCD Type 2 у сховищі).
   ValidTo IS NULL = поточний запис. */
CREATE TABLE dbo.EmployeePositions (
    EmployeePositionID INT IDENTITY(1,1) NOT NULL,
    EmployeeID         INT               NOT NULL,
    PositionID         INT               NOT NULL,
    MonthlySalary      DECIMAL(10,2)     NOT NULL,
    HourlyRate         DECIMAL(8,2)      NOT NULL,   -- ставка для обліку вартості робіт
    ValidFrom          DATE              NOT NULL,
    ValidTo            DATE              NULL,
    CONSTRAINT PK_EmployeePositions PRIMARY KEY (EmployeePositionID)
);

/* ---------- Проекти ---------- */
CREATE TABLE dbo.Projects (
    ProjectID       INT IDENTITY(1,1) NOT NULL,
    ProjectCode     NVARCHAR(20)      NOT NULL,
    ProjectName     NVARCHAR(250)     NOT NULL,
    CustomerID      INT               NOT NULL,
    CategoryID      INT               NOT NULL,
    ManagerID       INT               NOT NULL,      -- керівник проекту (Employees)
    StartDate       DATE              NOT NULL,
    PlannedEndDate  DATE              NOT NULL,
    ActualEndDate   DATE              NULL,
    Budget          DECIMAL(14,2)     NOT NULL,
    ProjectStatus   NVARCHAR(20)      NOT NULL,      -- Planned / InProgress / Completed / OnHold / Cancelled
    Priority        TINYINT           NOT NULL CONSTRAINT DF_Projects_Priority DEFAULT (3),
    CONSTRAINT PK_Projects PRIMARY KEY (ProjectID)
);

/* Призначення виконавців на проекти */
CREATE TABLE dbo.ProjectAssignments (
    AssignmentID      INT IDENTITY(1,1) NOT NULL,
    ProjectID         INT               NOT NULL,
    EmployeeID        INT               NOT NULL,
    ProjectRole       NVARCHAR(60)      NOT NULL,
    AssignedFrom      DATE              NOT NULL,
    AssignedTo        DATE              NULL,
    AllocationPercent TINYINT           NOT NULL CONSTRAINT DF_Assign_Alloc DEFAULT (100),
    CONSTRAINT PK_ProjectAssignments PRIMARY KEY (AssignmentID)
);

/* ---------- Звіти про роботу (основна таблиця фактів, >= 500 000) ---------- */
CREATE TABLE dbo.WorkReports (
    ReportID        BIGINT IDENTITY(1,1) NOT NULL,
    ProjectID       INT               NOT NULL,
    EmployeeID      INT               NOT NULL,
    WorkTypeID      INT               NOT NULL,
    ReportDate      DATE              NOT NULL,
    HoursWorked     DECIMAL(4,2)      NOT NULL,
    HourlyRate      DECIMAL(8,2)      NOT NULL,      -- ставка на дату роботи (знімок)
    Description     NVARCHAR(500)     NULL,
    ApprovalStatus  NVARCHAR(20)      NOT NULL CONSTRAINT DF_WorkReports_Appr DEFAULT ('Approved'),
    LineCost        AS CAST(HoursWorked * HourlyRate AS DECIMAL(12,2)) PERSISTED,
    CONSTRAINT PK_WorkReports PRIMARY KEY (ReportID)
);

/* ---------- Рахунки замовникам ---------- */
CREATE TABLE dbo.Invoices (
    InvoiceID       INT IDENTITY(1,1) NOT NULL,
    InvoiceNumber   NVARCHAR(30)      NOT NULL,
    ProjectID       INT               NOT NULL,
    IssueDate       DATE              NOT NULL,
    DueDate         DATE              NOT NULL,
    Amount          DECIMAL(14,2)     NOT NULL,
    PaidAmount      DECIMAL(14,2)     NOT NULL CONSTRAINT DF_Invoices_Paid DEFAULT (0),
    PaidDate        DATE              NULL,
    InvoiceStatus   NVARCHAR(20)      NOT NULL,      -- Issued / PartiallyPaid / Paid / Overdue / Cancelled
    CONSTRAINT PK_Invoices PRIMARY KEY (InvoiceID)
);

/* ---------- Зарплата ---------- */
CREATE TABLE dbo.Salaries (
    SalaryID        BIGINT IDENTITY(1,1) NOT NULL,
    EmployeeID      INT               NOT NULL,
    PositionID      INT               NOT NULL,      -- посада на момент нарахування
    PeriodYear      SMALLINT          NOT NULL,
    PeriodMonth     TINYINT           NOT NULL,
    BaseAmount      DECIMAL(12,2)     NOT NULL,
    BonusAmount     DECIMAL(12,2)     NOT NULL CONSTRAINT DF_Salaries_Bonus DEFAULT (0),
    HoursWorked     DECIMAL(6,2)      NOT NULL CONSTRAINT DF_Salaries_Hours DEFAULT (0),
    TaxAmount       DECIMAL(12,2)     NOT NULL,
    PaymentDate     DATE              NULL,
    PaymentStatus   NVARCHAR(20)      NOT NULL CONSTRAINT DF_Salaries_Status DEFAULT ('Pending'),
    GrossAmount     AS CAST(BaseAmount + BonusAmount AS DECIMAL(12,2)) PERSISTED,
    NetAmount       AS CAST(BaseAmount + BonusAmount - TaxAmount AS DECIMAL(12,2)) PERSISTED,
    CONSTRAINT PK_Salaries PRIMARY KEY (SalaryID)
);
GO