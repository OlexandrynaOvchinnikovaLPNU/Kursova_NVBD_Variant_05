/* Наповнення виміру часу 2014-01-01 .. 2030-12-31.
   Свята — фіксовані дати (1.01, 8.03, 1.05, 28.06, 24.08, 25.12); рухомі свята
   (Великдень, Трійця) не враховані — це спрощення, його варто згадати в записці. */
USE ProjectsDW;
GO
SET NOCOUNT ON;

DECLARE @From DATE = '2014-01-01';
DECLARE @To   DATE = '2030-12-31';

;WITH Nums AS (
    SELECT TOP (DATEDIFF(DAY, @From, @To) + 1)
           n = ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) - 1
    FROM sys.all_columns a CROSS JOIN sys.all_columns b
),
D AS (SELECT d = DATEADD(DAY, n, @From) FROM Nums)
INSERT dbo.DimDate (DateKey, FullDate, CalendarYear, QuarterNumber, QuarterName, QuarterYearName,
                    MonthNumber, MonthName, YearMonth, YearMonthName, DayOfMonth,
                    DayOfWeekNumber, DayOfWeekName, WeekOfYear, IsWeekend, IsHoliday, IsWorkDay)
SELECT CONVERT(INT, CONVERT(CHAR(8), D.d, 112)),
       D.d,
       YEAR(D.d),
       DATEPART(QUARTER, D.d),
       N'Q' + CAST(DATEPART(QUARTER, D.d) AS NVARCHAR(1)),
       N'Q' + CAST(DATEPART(QUARTER, D.d) AS NVARCHAR(1)) + N' ' + CAST(YEAR(D.d) AS NVARCHAR(4)),
       MONTH(D.d),
       m.MonthName,
       YEAR(D.d) * 100 + MONTH(D.d),
       m.MonthName + N' ' + CAST(YEAR(D.d) AS NVARCHAR(4)),
       DAY(D.d),
       w.wd,
       CHOOSE(w.wd, N'Понеділок', N'Вівторок', N'Середа', N'Четвер', N'П''ятниця', N'Субота', N'Неділя'),
       DATEPART(ISO_WEEK, D.d),
       CASE WHEN w.wd >= 6 THEN 1 ELSE 0 END,
       h.IsHoliday,
       CASE WHEN w.wd < 6 AND h.IsHoliday = 0 THEN 1 ELSE 0 END
FROM D
CROSS APPLY (SELECT wd = CAST((DATEDIFF(DAY, '19000101', D.d) % 7) + 1 AS TINYINT)) w
CROSS APPLY (SELECT MonthName = CHOOSE(MONTH(D.d), N'Січень', N'Лютий', N'Березень', N'Квітень', N'Травень', N'Червень',
                                                    N'Липень', N'Серпень', N'Вересень', N'Жовтень', N'Листопад', N'Грудень')) m
CROSS APPLY (SELECT IsHoliday = CAST(CASE WHEN (MONTH(D.d) = 1 AND DAY(D.d) = 1)
                                            OR (MONTH(D.d) = 3 AND DAY(D.d) = 8)
                                            OR (MONTH(D.d) = 5 AND DAY(D.d) = 1)
                                            OR (MONTH(D.d) = 6 AND DAY(D.d) = 28)
                                            OR (MONTH(D.d) = 8 AND DAY(D.d) = 24)
                                            OR (MONTH(D.d) = 12 AND DAY(D.d) = 25)
                                       THEN 1 ELSE 0 END AS BIT)) h
ORDER BY D.d;

SELECT COUNT(*) AS DimDateRows, MIN(FullDate) AS MinDate, MAX(FullDate) AS MaxDate FROM dbo.DimDate;
GO