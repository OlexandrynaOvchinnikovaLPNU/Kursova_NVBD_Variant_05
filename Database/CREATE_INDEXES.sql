USE ProjectsDB;
GO


CREATE NONCLUSTERED INDEX IX_WorkReports_Project_Date
    ON dbo.WorkReports (ProjectID, ReportDate) INCLUDE (EmployeeID, HoursWorked, LineCost);
CREATE NONCLUSTERED INDEX IX_WorkReports_Employee_Date
    ON dbo.WorkReports (EmployeeID, ReportDate) INCLUDE (ProjectID, HoursWorked, LineCost);
CREATE NONCLUSTERED INDEX IX_WorkReports_WorkType
    ON dbo.WorkReports (WorkTypeID);


CREATE NONCLUSTERED INDEX IX_Projects_Customer       ON dbo.Projects (CustomerID);
CREATE NONCLUSTERED INDEX IX_Projects_Category_Status ON dbo.Projects (CategoryID, ProjectStatus) INCLUDE (Budget, StartDate);
CREATE NONCLUSTERED INDEX IX_Projects_StartDate      ON dbo.Projects (StartDate);
CREATE NONCLUSTERED INDEX IX_Projects_Manager        ON dbo.Projects (ManagerID);


CREATE NONCLUSTERED INDEX IX_Assignments_Employee ON dbo.ProjectAssignments (EmployeeID, ProjectID);
CREATE NONCLUSTERED INDEX IX_Assignments_Project  ON dbo.ProjectAssignments (ProjectID, EmployeeID) INCLUDE (AssignedFrom, AssignedTo);
CREATE NONCLUSTERED INDEX IX_EmpPositions_Position ON dbo.EmployeePositions (PositionID) INCLUDE (EmployeeID, ValidFrom, ValidTo);


CREATE NONCLUSTERED INDEX IX_Invoices_Project      ON dbo.Invoices (ProjectID) INCLUDE (Amount, PaidAmount, IssueDate);
CREATE NONCLUSTERED INDEX IX_Invoices_Status_Due   ON dbo.Invoices (InvoiceStatus, DueDate);


CREATE NONCLUSTERED INDEX IX_Salaries_Period   ON dbo.Salaries (PeriodYear, PeriodMonth) INCLUDE (EmployeeID, PositionID, NetAmount);
CREATE NONCLUSTERED INDEX IX_Salaries_Position ON dbo.Salaries (PositionID, PeriodYear, PeriodMonth) INCLUDE (GrossAmount, NetAmount);


CREATE NONCLUSTERED INDEX IX_Customers_Status_Type ON dbo.Customers (CustomerStatus, CustomerType);
CREATE NONCLUSTERED INDEX IX_Customers_Name        ON dbo.Customers (CustomerName);
GO
