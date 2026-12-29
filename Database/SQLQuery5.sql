/* Нарахування зарплати за всі 60 місяців історії.
   ЗАПУСКАТИ ПІСЛЯ GENERATE_DATA.sql і CREATE_PROCEDURES.sql. */
USE ProjectsDB;
GO
SET NOCOUNT ON;

DECLARE @d DATE = '2021-10-01';
DECLARE @last DATE = '2026-09-01';
DECLARE @y SMALLINT, @m TINYINT;
CREATE TABLE #Log (SalariesCreated INT);

WHILE @d <= @last
BEGIN
    SET @y = YEAR(@d);
    SET @m = MONTH(@d);
    INSERT #Log EXEC dbo.usp_CalculateMonthlySalary @Year = @y, @Month = @m;
    SET @d = DATEADD(MONTH, 1, @d);
END

SELECT SUM(SalariesCreated) AS TotalSalaryRows FROM #Log;
DROP TABLE #Log;
GO