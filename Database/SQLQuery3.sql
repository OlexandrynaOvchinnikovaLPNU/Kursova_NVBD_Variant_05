/* Крок 3: UNIQUE, CHECK, FOREIGN KEY */
USE ProjectsDB;
GO

/* ---------- UNIQUE ---------- */
ALTER TABLE dbo.ProjectCategories ADD CONSTRAINT UQ_ProjectCategories_Name   UNIQUE (CategoryName);
ALTER TABLE dbo.WorkTypes         ADD CONSTRAINT UQ_WorkTypes_Name           UNIQUE (WorkTypeName);
ALTER TABLE dbo.Positions         ADD CONSTRAINT UQ_Positions_Name           UNIQUE (PositionName);
ALTER TABLE dbo.Customers         ADD CONSTRAINT UQ_Customers_Email          UNIQUE (Email);
ALTER TABLE dbo.Employees         ADD CONSTRAINT UQ_Employees_Email          UNIQUE (Email);
ALTER TABLE dbo.Projects          ADD CONSTRAINT UQ_Projects_Code            UNIQUE (ProjectCode);
ALTER TABLE dbo.Invoices          ADD CONSTRAINT UQ_Invoices_Number          UNIQUE (InvoiceNumber);
ALTER TABLE dbo.ProjectAssignments ADD CONSTRAINT UQ_Assignments_Proj_Emp_From UNIQUE (ProjectID, EmployeeID, AssignedFrom);
ALTER TABLE dbo.Salaries          ADD CONSTRAINT UQ_Salaries_Emp_Period      UNIQUE (EmployeeID, PeriodYear, PeriodMonth);
ALTER TABLE dbo.EmployeePositions ADD CONSTRAINT UQ_EmpPositions_Emp_From    UNIQUE (EmployeeID, ValidFrom);
GO

/* ---------- CHECK ---------- */
ALTER TABLE dbo.Positions ADD CONSTRAINT CK_Positions_Salary
    CHECK (MinMonthlySalary > 0 AND MaxMonthlySalary >= MinMonthlySalary);

ALTER TABLE dbo.Customers ADD CONSTRAINT CK_Customers_Type
    CHECK (CustomerType IN ('Company','Individual','Government'));
ALTER TABLE dbo.Customers ADD CONSTRAINT CK_Customers_Status
    CHECK (CustomerStatus IN ('Prospect','Active','Inactive'));

ALTER TABLE dbo.Employees ADD CONSTRAINT CK_Employees_Hire  CHECK (BirthDate < HireDate);
ALTER TABLE dbo.Employees ADD CONSTRAINT CK_Employees_Term  CHECK (TerminationDate IS NULL OR TerminationDate >= HireDate);

ALTER TABLE dbo.EmployeePositions ADD CONSTRAINT CK_EmpPositions_Amounts CHECK (MonthlySalary > 0 AND HourlyRate > 0);
ALTER TABLE dbo.EmployeePositions ADD CONSTRAINT CK_EmpPositions_Dates   CHECK (ValidTo IS NULL OR ValidTo >= ValidFrom);

ALTER TABLE dbo.Projects ADD CONSTRAINT CK_Projects_Budget    CHECK (Budget > 0);
ALTER TABLE dbo.Projects ADD CONSTRAINT CK_Projects_Planned   CHECK (PlannedEndDate >= StartDate);
ALTER TABLE dbo.Projects ADD CONSTRAINT CK_Projects_Actual    CHECK (ActualEndDate IS NULL OR ActualEndDate >= StartDate);
ALTER TABLE dbo.Projects ADD CONSTRAINT CK_Projects_Status    CHECK (ProjectStatus IN ('Planned','InProgress','Completed','OnHold','Cancelled'));
ALTER TABLE dbo.Projects ADD CONSTRAINT CK_Projects_Priority  CHECK (Priority BETWEEN 1 AND 5);
ALTER TABLE dbo.Projects ADD CONSTRAINT CK_Projects_CompletedHasEnd
    CHECK (ProjectStatus <> 'Completed' OR ActualEndDate IS NOT NULL);

ALTER TABLE dbo.ProjectAssignments ADD CONSTRAINT CK_Assign_Alloc CHECK (AllocationPercent BETWEEN 1 AND 100);
ALTER TABLE dbo.ProjectAssignments ADD CONSTRAINT CK_Assign_Dates CHECK (AssignedTo IS NULL OR AssignedTo >= AssignedFrom);

ALTER TABLE dbo.WorkReports ADD CONSTRAINT CK_WorkReports_Hours  CHECK (HoursWorked > 0 AND HoursWorked <= 12);
ALTER TABLE dbo.WorkReports ADD CONSTRAINT CK_WorkReports_Rate   CHECK (HourlyRate > 0);
ALTER TABLE dbo.WorkReports ADD CONSTRAINT CK_WorkReports_Status CHECK (ApprovalStatus IN ('Pending','Approved','Rejected'));

ALTER TABLE dbo.Invoices ADD CONSTRAINT CK_Invoices_Amount CHECK (Amount > 0);
ALTER TABLE dbo.Invoices ADD CONSTRAINT CK_Invoices_Paid   CHECK (PaidAmount >= 0 AND PaidAmount <= Amount);
ALTER TABLE dbo.Invoices ADD CONSTRAINT CK_Invoices_Dates  CHECK (DueDate >= IssueDate);
ALTER TABLE dbo.Invoices ADD CONSTRAINT CK_Invoices_Status CHECK (InvoiceStatus IN ('Issued','PartiallyPaid','Paid','Overdue','Cancelled'));

ALTER TABLE dbo.Salaries ADD CONSTRAINT CK_Salaries_Month   CHECK (PeriodMonth BETWEEN 1 AND 12);
ALTER TABLE dbo.Salaries ADD CONSTRAINT CK_Salaries_Year    CHECK (PeriodYear BETWEEN 2000 AND 2100);
ALTER TABLE dbo.Salaries ADD CONSTRAINT CK_Salaries_Amounts CHECK (BaseAmount >= 0 AND BonusAmount >= 0 AND TaxAmount >= 0 AND HoursWorked >= 0);
ALTER TABLE dbo.Salaries ADD CONSTRAINT CK_Salaries_Status  CHECK (PaymentStatus IN ('Pending','Paid'));
GO

/* ---------- FOREIGN KEY ---------- */
ALTER TABLE dbo.EmployeePositions ADD CONSTRAINT FK_EmpPositions_Employees FOREIGN KEY (EmployeeID) REFERENCES dbo.Employees(EmployeeID);
ALTER TABLE dbo.EmployeePositions ADD CONSTRAINT FK_EmpPositions_Positions FOREIGN KEY (PositionID) REFERENCES dbo.Positions(PositionID);

ALTER TABLE dbo.Projects ADD CONSTRAINT FK_Projects_Customers  FOREIGN KEY (CustomerID) REFERENCES dbo.Customers(CustomerID);
ALTER TABLE dbo.Projects ADD CONSTRAINT FK_Projects_Categories FOREIGN KEY (CategoryID) REFERENCES dbo.ProjectCategories(CategoryID);
ALTER TABLE dbo.Projects ADD CONSTRAINT FK_Projects_Manager    FOREIGN KEY (ManagerID)  REFERENCES dbo.Employees(EmployeeID);

ALTER TABLE dbo.ProjectAssignments ADD CONSTRAINT FK_Assign_Projects  FOREIGN KEY (ProjectID)  REFERENCES dbo.Projects(ProjectID);
ALTER TABLE dbo.ProjectAssignments ADD CONSTRAINT FK_Assign_Employees FOREIGN KEY (EmployeeID) REFERENCES dbo.Employees(EmployeeID);

ALTER TABLE dbo.WorkReports ADD CONSTRAINT FK_WorkReports_Projects  FOREIGN KEY (ProjectID)  REFERENCES dbo.Projects(ProjectID);
ALTER TABLE dbo.WorkReports ADD CONSTRAINT FK_WorkReports_Employees FOREIGN KEY (EmployeeID) REFERENCES dbo.Employees(EmployeeID);
ALTER TABLE dbo.WorkReports ADD CONSTRAINT FK_WorkReports_WorkTypes FOREIGN KEY (WorkTypeID) REFERENCES dbo.WorkTypes(WorkTypeID);

ALTER TABLE dbo.Invoices ADD CONSTRAINT FK_Invoices_Projects FOREIGN KEY (ProjectID) REFERENCES dbo.Projects(ProjectID);

ALTER TABLE dbo.Salaries ADD CONSTRAINT FK_Salaries_Employees FOREIGN KEY (EmployeeID) REFERENCES dbo.Employees(EmployeeID);
ALTER TABLE dbo.Salaries ADD CONSTRAINT FK_Salaries_Positions FOREIGN KEY (PositionID) REFERENCES dbo.Positions(PositionID);
GO