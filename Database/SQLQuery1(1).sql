/* =====================================================================
   Курсова NVBD, Варіант 5 "Виконання проектів"
   Етап 2: генерація даних (власний set-based T-SQL, без Redgate)

   ЗАПУСКАТИ: після CREATE_DATABASE, CREATE_TABLES, CREATE_CONSTRAINTS.
   НЕ ЗАПУСКАТИ частинами — скрипт виконується як один пакет (без GO).
   Очікуваний результат (приблизно):
       Customers 100 000 | Employees 600 | Projects 5 500
       ProjectAssignments ~16 000 | WorkReports ~700 000 | Invoices ~15 000
   Час виконання: кілька хвилин.
   Повторний запуск: поставити @Reset = 1.
   ===================================================================== */
USE ProjectsDB;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Reset        BIT  = 0;
DECLARE @HistStart    DATE = '2021-10-01';   -- початок історії (5 років)
DECLARE @HistEnd      DATE = '2026-09-30';   -- "сьогодні" для даних
DECLARE @HireFrom     DATE = '2012-01-01';
DECLARE @HireTo       DATE = '2026-06-30';
DECLARE @CustFrom     DATE = '2014-01-01';
DECLARE @ProjStartMax DATE = '2026-03-31';
DECLARE @Employees    INT  = 600;
DECLARE @Customers    INT  = 100000;
DECLARE @Projects     INT  = 5500;

DROP TABLE IF EXISTS #N, #Cal, #W, #Cities, #EmpSeed, #EmpPlan, #CustSeed, #ProjSeed, #MgrPool, #ProjPlan, #Slot, #Asg, #Rep, #InvPlan;

BEGIN TRY

/* ---------- 0. Підготовка ---------- */
IF @Reset = 1
BEGIN
    RAISERROR(N'Очищення існуючих даних...', 0, 1) WITH NOWAIT;
    DELETE FROM dbo.WorkReports;
    DELETE FROM dbo.Invoices;
    DELETE FROM dbo.Salaries;
    DELETE FROM dbo.ProjectAssignments;
    DELETE FROM dbo.Projects;
    DELETE FROM dbo.EmployeePositions;
    DELETE FROM dbo.Employees;
    DELETE FROM dbo.Customers;
    DELETE FROM dbo.WorkTypes;
    DELETE FROM dbo.ProjectCategories;
    DELETE FROM dbo.Positions;
    DBCC CHECKIDENT ('dbo.WorkReports', RESEED, 0)        WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.Invoices', RESEED, 0)           WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.Salaries', RESEED, 0)           WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.ProjectAssignments', RESEED, 0) WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.Projects', RESEED, 0)           WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.EmployeePositions', RESEED, 0)  WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.Employees', RESEED, 0)          WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.Customers', RESEED, 0)          WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.WorkTypes', RESEED, 0)          WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.ProjectCategories', RESEED, 0)  WITH NO_INFOMSGS;
    DBCC CHECKIDENT ('dbo.Positions', RESEED, 0)          WITH NO_INFOMSGS;
END

IF EXISTS (SELECT 1 FROM dbo.Employees) OR EXISTS (SELECT 1 FROM dbo.Customers) OR EXISTS (SELECT 1 FROM dbo.Projects)
    THROW 50100, N'Таблиці не порожні. Встановіть @Reset = 1 для повторної генерації.', 1;

/* Якщо тригери вже створені — вимикаємо на час завантаження (увімкнемо в кінці) */
IF OBJECT_ID(N'dbo.trg_WorkReports_Validate', N'TR') IS NOT NULL DISABLE TRIGGER dbo.trg_WorkReports_Validate ON dbo.WorkReports;
IF OBJECT_ID(N'dbo.trg_EmployeePositions_NoOverlap', N'TR') IS NOT NULL DISABLE TRIGGER dbo.trg_EmployeePositions_NoOverlap ON dbo.EmployeePositions;
IF OBJECT_ID(N'dbo.trg_Invoices_SetStatus', N'TR') IS NOT NULL DISABLE TRIGGER dbo.trg_Invoices_SetStatus ON dbo.Invoices;

/* Таблиця чисел */
SELECT TOP (200000) n = CAST(ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS INT)
INTO #N
FROM sys.all_columns a CROSS JOIN sys.all_columns b;
CREATE UNIQUE CLUSTERED INDEX IX_N ON #N (n);

/* Календар історії (робочі дні = пн-пт) */
SELECT TOP (DATEDIFF(DAY, @HistStart, @HistEnd) + 1)
       d      = DATEADD(DAY, n - 1, @HistStart),
       IsWork = CASE WHEN DATEDIFF(DAY, '19000101', DATEADD(DAY, n - 1, @HistStart)) % 7 IN (5, 6) THEN 0 ELSE 1 END
INTO #Cal
FROM #N ORDER BY n;
CREATE UNIQUE CLUSTERED INDEX IX_Cal ON #Cal (d);

/* Словники для імен, назв тощо */
CREATE TABLE #W (Kind VARCHAR(10) NOT NULL, Idx INT NOT NULL, V NVARCHAR(100) NOT NULL);

INSERT #W (Kind, Idx, V)
SELECT 'M', ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), v FROM (VALUES
 (N'Олександр'),(N'Андрій'),(N'Сергій'),(N'Володимир'),(N'Дмитро'),(N'Максим'),(N'Іван'),(N'Тарас'),(N'Богдан'),(N'Юрій'),
 (N'Олег'),(N'Віктор'),(N'Роман'),(N'Артем'),(N'Михайло'),(N'Павло'),(N'Назар'),(N'Ярослав'),(N'Євген'),(N'Данило')) x(v);

INSERT #W (Kind, Idx, V)
SELECT 'F', ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), v FROM (VALUES
 (N'Олена'),(N'Наталія'),(N'Ірина'),(N'Марія'),(N'Оксана'),(N'Тетяна'),(N'Анна'),(N'Юлія'),(N'Катерина'),(N'Вікторія'),
 (N'Софія'),(N'Людмила'),(N'Дарина'),(N'Марина'),(N'Христина'),(N'Аліна'),(N'Валентина'),(N'Світлана'),(N'Ольга'),(N'Яна')) x(v);

INSERT #W (Kind, Idx, V)
SELECT 'L', ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), v FROM (VALUES
 (N'Коваленко'),(N'Шевченко'),(N'Бондаренко'),(N'Бойко'),(N'Ткаченко'),(N'Кравченко'),(N'Ковальчук'),(N'Олійник'),(N'Шевчук'),(N'Мельник'),
 (N'Мороз'),(N'Лисенко'),(N'Гнатюк'),(N'Петренко'),(N'Савчук'),(N'Гриценко'),(N'Поліщук'),(N'Марченко'),(N'Руденко'),(N'Клименко')) x(v);

INSERT #W (Kind, Idx, V)
SELECT 'C1', ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), v FROM (VALUES
 (N'Нова'),(N'Глобал'),(N'Техно'),(N'Інфо'),(N'Укр'),(N'Софт'),(N'Дата'),(N'Смарт'),(N'Прайм'),(N'Вектор'),
 (N'Альфа'),(N'Оптима'),(N'Дніпро'),(N'Карпати'),(N'Галичина'),(N'Столиця'),(N'Мега'),(N'Едельвейс'),(N'Баланс'),(N'Горизонт')) x(v);

INSERT #W (Kind, Idx, V)
SELECT 'C2', ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), v FROM (VALUES
 (N'Системс'),(N'Логістик'),(N'Трейд'),(N'Груп'),(N'Сервіс'),(N'Інвест'),(N'Холдинг'),(N'Продакшн'),(N'Девелопмент'),(N'Консалтинг'),
 (N'Медіа'),(N'Енерго'),(N'Агро'),(N'Фарма'),(N'Телеком'),(N'Транс'),(N'Метал'),(N'Ритейл'),(N'Солюшнс'),(N'Технолоджі')) x(v);

INSERT #W (Kind, Idx, V)
SELECT 'DEP', ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), v FROM (VALUES
 (N'освіти'),(N'охорони здоров''я'),(N'цифрового розвитку'),(N'транспорту'),(N'житлово-комунального господарства'),
 (N'культури'),(N'економіки'),(N'соціальної політики')) x(v);

INSERT #W (Kind, Idx, V)
SELECT 'MAIL', ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), v FROM (VALUES
 (N'gmail.com'),(N'ukr.net'),(N'outlook.com'),(N'i.ua')) x(v);

INSERT #W (Kind, Idx, V)
SELECT 'NOUN', ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), v FROM (VALUES
 (N'Портал'),(N'Платформа'),(N'Система'),(N'Застосунок'),(N'Сервіс'),(N'Модуль'),(N'Дашборд'),(N'Міграція')) x(v);

INSERT #W (Kind, Idx, V)
SELECT 'DOM', ROW_NUMBER() OVER (ORDER BY (SELECT NULL)), v FROM (VALUES
 (N'обліку клієнтів'),(N'логістики'),(N'фінансової звітності'),(N'управління складом'),(N'електронного документообігу'),
 (N'онлайн-замовлень'),(N'аналітики продажів'),(N'управління персоналом'),(N'підтримки клієнтів'),(N'бронювання послуг'),
 (N'моніторингу обладнання'),(N'електронної комерції'),(N'навчання персоналу'),(N'управління контрактами'),(N'планування ресурсів'),
 (N'мобільного банкінгу'),(N'лояльності клієнтів'),(N'інтеграції платежів'),(N'візуалізації даних'),(N'управління запасами')) x(v);

CREATE TABLE #Cities (Idx INT NOT NULL, City NVARCHAR(80) NOT NULL, Country NVARCHAR(60) NOT NULL);
INSERT #Cities (Idx, City, Country) VALUES
 (1,N'Київ',N'Україна'),(2,N'Львів',N'Україна'),(3,N'Харків',N'Україна'),(4,N'Одеса',N'Україна'),(5,N'Дніпро',N'Україна'),
 (6,N'Запоріжжя',N'Україна'),(7,N'Вінниця',N'Україна'),(8,N'Полтава',N'Україна'),(9,N'Чернівці',N'Україна'),(10,N'Івано-Франківськ',N'Україна'),
 (11,N'Луцьк',N'Україна'),(12,N'Тернопіль',N'Україна'),(13,N'Житомир',N'Україна'),(14,N'Черкаси',N'Україна'),(15,N'Ужгород',N'Україна'),
 (16,N'Варшава',N'Польща'),(17,N'Берлін',N'Німеччина'),(18,N'Прага',N'Чехія');

DECLARE @nM INT = (SELECT COUNT(*) FROM #W WHERE Kind = 'M');
DECLARE @nF INT = (SELECT COUNT(*) FROM #W WHERE Kind = 'F');
DECLARE @nL INT = (SELECT COUNT(*) FROM #W WHERE Kind = 'L');
DECLARE @nC1 INT = (SELECT COUNT(*) FROM #W WHERE Kind = 'C1');
DECLARE @nC2 INT = (SELECT COUNT(*) FROM #W WHERE Kind = 'C2');
DECLARE @nDEP INT = (SELECT COUNT(*) FROM #W WHERE Kind = 'DEP');
DECLARE @nMAIL INT = (SELECT COUNT(*) FROM #W WHERE Kind = 'MAIL');
DECLARE @nNOUN INT = (SELECT COUNT(*) FROM #W WHERE Kind = 'NOUN');
DECLARE @nDOM INT = (SELECT COUNT(*) FROM #W WHERE Kind = 'DOM');

/* ---------- 1. Довідники ---------- */
RAISERROR(N'[1/9] Довідники...', 0, 1) WITH NOWAIT;

INSERT dbo.ProjectCategories (CategoryName, Description) VALUES
 (N'Веб-розробка',               N'Сайти, портали, веб-застосунки'),
 (N'Мобільні застосунки',        N'iOS/Android-додатки'),
 (N'Корпоративні системи',       N'ERP, CRM, документообіг'),
 (N'Аналітика та BI',            N'Сховища даних, звітність, дашборди'),
 (N'Інфраструктура та DevOps',   N'CI/CD, хмарна інфраструктура, моніторинг'),
 (N'Дизайн та брендинг',         N'UI/UX, фірмовий стиль'),
 (N'Тестування та QA',           N'Ручне та автоматизоване тестування'),
 (N'Консалтинг',                 N'Аудит, оцінка, рекомендації'),
 (N'Інтеграції та API',          N'Інтеграція систем, платіжні шлюзи'),
 (N'Штучний інтелект та ML',     N'Моделі, рекомендаційні системи');

INSERT dbo.WorkTypes (WorkTypeName, IsBillable) VALUES
 (N'Аналіз вимог', 1),(N'Проектування', 1),(N'Розробка', 1),(N'Код-рев''ю', 1),(N'Тестування', 1),(N'Документація', 1),
 (N'Зустрічі із замовником', 1),(N'Розгортання', 1),(N'Підтримка', 1),(N'Внутрішні наради', 0),(N'Навчання', 0),(N'Дослідження (R&D)', 0);

INSERT dbo.Positions (PositionName, MinMonthlySalary, MaxMonthlySalary) VALUES
 (N'Молодший розробник',   35000,  55000),   -- 1
 (N'Розробник',            60000,  95000),   -- 2
 (N'Старший розробник',   100000, 150000),   -- 3
 (N'Технічний лідер',     140000, 200000),   -- 4
 (N'QA-інженер',           45000,  85000),   -- 5
 (N'Бізнес-аналітик',      55000,  95000),   -- 6
 (N'UI/UX-дизайнер',       50000,  90000),   -- 7
 (N'DevOps-інженер',       80000, 135000),   -- 8
 (N'Керівник проектів',    95000, 165000),   -- 9
 (N'Технічний письменник', 35000,  60000);   -- 10

/* ---------- 2. Виконавці та історія посад ---------- */
RAISERROR(N'[2/9] Виконавці та історія посад...', 0, 1) WITH NOWAIT;

SELECT n,
       g          = n % 2,
       rFirst     = ABS(CHECKSUM(NEWID()) % 1000000007),
       rLast      = ABS(CHECKSUM(NEWID()) % 1000000007),
       rHire      = ABS(CHECKSUM(NEWID()) % 1000000007),
       rHireGrp   = ABS(CHECKSUM(NEWID()) % 1000000007) % 100,
       rBirth     = ABS(CHECKSUM(NEWID()) % 1000000007),
       rTermFlag  = ABS(CHECKSUM(NEWID()) % 1000000007) % 100,
       rTermDays  = ABS(CHECKSUM(NEWID()) % 1000000007),
       rPos       = ABS(CHECKSUM(NEWID()) % 1000000007) % 100,
       rSal       = ABS(CHECKSUM(NEWID()) % 1000000007) % 1000,
       rPromoFlag = ABS(CHECKSUM(NEWID()) % 1000000007) % 100,
       rPromoDays = ABS(CHECKSUM(NEWID()) % 1000000007),
       rSal2      = ABS(CHECKSUM(NEWID()) % 1000000007) % 1000,
       rPhone     = ABS(CHECKSUM(NEWID()) % 1000000007)
INTO #EmpSeed
FROM #N WHERE n <= @Employees;

SELECT s.n AS EmployeeID, s.g, s.rFirst, s.rLast, s.rBirth, s.rPhone, s.rSal2,
       h.Hire, t.Term, p.Pos1,
       CAST(ROUND(pos.MinMonthlySalary + (pos.MaxMonthlySalary - pos.MinMonthlySalary) * (s.rSal / 1000.0), -2) AS DECIMAL(10,2)) AS Sal1,
       pr.Promo,
       CASE p.Pos1 WHEN 1 THEN 2 WHEN 2 THEN 3 WHEN 3 THEN 4 ELSE p.Pos1 END AS Pos2
INTO #EmpPlan
FROM #EmpSeed s
CROSS APPLY (SELECT Hire = CASE WHEN s.rHireGrp < 70
                 THEN DATEADD(DAY, s.rHire % DATEDIFF(DAY, @HireFrom, @HistStart), @HireFrom)
                 ELSE DATEADD(DAY, s.rHire % DATEDIFF(DAY, @HistStart, @HireTo), @HistStart) END) h
CROSS APPLY (SELECT Term = CASE WHEN s.rTermFlag < 15
                                 AND DATEADD(DAY, 200 + s.rTermDays % 900, h.Hire) <= @HistEnd
                                THEN DATEADD(DAY, 200 + s.rTermDays % 900, h.Hire) END) t
CROSS APPLY (SELECT Pos1 = CASE WHEN s.rPos < 12 THEN 1 WHEN s.rPos < 41 THEN 2 WHEN s.rPos < 53 THEN 3
                                WHEN s.rPos < 57 THEN 4 WHEN s.rPos < 68 THEN 5 WHEN s.rPos < 74 THEN 6
                                WHEN s.rPos < 79 THEN 7 WHEN s.rPos < 84 THEN 8 WHEN s.rPos < 96 THEN 9 ELSE 10 END) p
JOIN dbo.Positions pos ON pos.PositionID = p.Pos1
CROSS APPLY (SELECT Promo = CASE WHEN s.rPromoFlag < 30
                                  AND DATEADD(DAY, 365 + s.rPromoDays % 700, h.Hire) <= @HistEnd
                                  AND (t.Term IS NULL OR DATEADD(DAY, 365 + s.rPromoDays % 700, h.Hire) < t.Term)
                                 THEN DATEADD(DAY, 365 + s.rPromoDays % 700, h.Hire) END) pr;

INSERT dbo.Employees (FirstName, LastName, BirthDate, Email, Phone, HireDate, TerminationDate)
SELECT f.V, l.V,
       DATEADD(DAY, -(22 * 365 + p.rBirth % (36 * 365)), p.Hire),
       N'emp' + CAST(p.EmployeeID AS NVARCHAR(10)) + N'@projects-company.ua',
       N'+38050' + RIGHT('0000000' + CAST(p.rPhone % 10000000 AS VARCHAR(7)), 7),
       p.Hire, p.Term
FROM #EmpPlan p
JOIN #W f ON f.Kind = CASE WHEN p.g = 1 THEN 'M' ELSE 'F' END
         AND f.Idx = p.rFirst % CASE WHEN p.g = 1 THEN @nM ELSE @nF END + 1
JOIN #W l ON l.Kind = 'L' AND l.Idx = p.rLast % @nL + 1
ORDER BY p.EmployeeID;

IF (SELECT MAX(EmployeeID) FROM dbo.Employees) <> @Employees
    THROW 50101, N'Ідентифікатори Employees не збігаються з очікуваними (чи не порожня БД?).', 1;

INSERT dbo.EmployeePositions (EmployeeID, PositionID, MonthlySalary, HourlyRate, ValidFrom, ValidTo)
SELECT p.EmployeeID, p.Pos1, p.Sal1,
       CAST(ROUND(p.Sal1 / 168.0 * 1.3, 2) AS DECIMAL(8,2)),
       p.Hire,
       CASE WHEN p.Promo IS NOT NULL THEN DATEADD(DAY, -1, p.Promo) ELSE p.Term END
FROM #EmpPlan p;

INSERT dbo.EmployeePositions (EmployeeID, PositionID, MonthlySalary, HourlyRate, ValidFrom, ValidTo)
SELECT p.EmployeeID, p.Pos2, x.Sal2,
       CAST(ROUND(x.Sal2 / 168.0 * 1.3, 2) AS DECIMAL(8,2)),
       p.Promo, p.Term
FROM #EmpPlan p
JOIN dbo.Positions n2 ON n2.PositionID = p.Pos2
CROSS APPLY (SELECT Sal2 = CAST(CASE WHEN r.v < n2.MinMonthlySalary THEN n2.MinMonthlySalary
                                     WHEN r.v > n2.MaxMonthlySalary THEN n2.MaxMonthlySalary
                                     ELSE r.v END AS DECIMAL(10,2))
             FROM (SELECT v = ROUND(p.Sal1 * (1.08 + p.rSal2 / 5000.0), -2)) r) x
WHERE p.Promo IS NOT NULL;

/* ---------- 3. Замовники (довідникова таблиця, 100 000) ---------- */
RAISERROR(N'[3/9] Замовники...', 0, 1) WITH NOWAIT;

SELECT n,
       rType  = ABS(CHECKSUM(NEWID()) % 1000000007) % 100,
       rA     = ABS(CHECKSUM(NEWID()) % 1000000007),
       rB     = ABS(CHECKSUM(NEWID()) % 1000000007),
       rC     = ABS(CHECKSUM(NEWID()) % 1000000007),
       rCity  = ABS(CHECKSUM(NEWID()) % 1000000007),
       rDate  = ABS(CHECKSUM(NEWID()) % 1000000007),
       rPhone = ABS(CHECKSUM(NEWID()) % 1000000007),
       rMail  = ABS(CHECKSUM(NEWID()) % 1000000007)
INTO #CustSeed
FROM #N WHERE n <= @Customers;

INSERT dbo.Customers (CustomerName, CustomerType, Country, City, Email, Phone, CustomerStatus, RegisteredDate)
SELECT CASE WHEN s.rType < 60 THEN N'ТОВ «' + w1.V + w2.V + N'»'
            WHEN s.rType < 90 THEN ln.V + N' ' + fn.V
            ELSE N'Управління ' + dep.V + N' (' + c.City + N')' END,
       CASE WHEN s.rType < 60 THEN 'Company' WHEN s.rType < 90 THEN 'Individual' ELSE 'Government' END,
       c.Country, c.City,
       N'client' + CAST(s.n AS NVARCHAR(10)) + N'@' + ml.V,
       N'+38067' + RIGHT('0000000' + CAST(s.rPhone % 10000000 AS VARCHAR(7)), 7),
       'Prospect',
       CASE WHEN s.n <= 40000
            THEN DATEADD(DAY, s.rDate % DATEDIFF(DAY, @CustFrom, @HistStart), @CustFrom)
            ELSE DATEADD(DAY, s.rDate % DATEDIFF(DAY, @CustFrom, @HistEnd), @CustFrom) END
FROM #CustSeed s
JOIN #W w1  ON w1.Kind  = 'C1'   AND w1.Idx  = s.rA % @nC1 + 1
JOIN #W w2  ON w2.Kind  = 'C2'   AND w2.Idx  = s.rB % @nC2 + 1
JOIN #W dep ON dep.Kind = 'DEP'  AND dep.Idx = s.rC % @nDEP + 1
JOIN #W ml  ON ml.Kind  = 'MAIL' AND ml.Idx  = s.rMail % @nMAIL + 1
JOIN #W ln  ON ln.Kind  = 'L'    AND ln.Idx  = s.rA % @nL + 1
JOIN #W fn  ON fn.Kind  = CASE WHEN s.n % 2 = 1 THEN 'M' ELSE 'F' END
           AND fn.Idx   = s.rB % CASE WHEN s.n % 2 = 1 THEN @nM ELSE @nF END + 1
JOIN #Cities c ON c.Idx = CASE WHEN s.rType >= 90 THEN s.rCity % 15 + 1 ELSE s.rCity % 18 + 1 END
ORDER BY s.n;

/* ---------- 4. Проекти ---------- */
RAISERROR(N'[4/9] Проекти...', 0, 1) WITH NOWAIT;

SELECT n,
       rStart   = ABS(CHECKSUM(NEWID()) % 1000000007),
       rDur     = ABS(CHECKSUM(NEWID()) % 1000000007),
       rStatus  = ABS(CHECKSUM(NEWID()) % 1000000007) % 100,
       rCust    = ABS(CHECKSUM(NEWID()) % 1000000007) % 10000,
       rCat     = ABS(CHECKSUM(NEWID()) % 1000000007),
       rMgr     = ABS(CHECKSUM(NEWID()) % 1000000007),
       rPrio    = ABS(CHECKSUM(NEWID()) % 1000000007),
       rEnd     = ABS(CHECKSUM(NEWID()) % 1000000007),
       rCancel  = ABS(CHECKSUM(NEWID()) % 1000000007),
       rHold    = ABS(CHECKSUM(NEWID()) % 1000000007),
       rPlanned = ABS(CHECKSUM(NEWID()) % 1000000007) % 100,
       rNoun    = ABS(CHECKSUM(NEWID()) % 1000000007),
       rDom     = ABS(CHECKSUM(NEWID()) % 1000000007),
       rTeam    = ABS(CHECKSUM(NEWID()) % 1000000007)
INTO #ProjSeed
FROM #N WHERE n <= @Projects;

/* Пул керівників проектів: PM, що працюють усю історію */
SELECT rn = ROW_NUMBER() OVER (ORDER BY EmployeeID), EmployeeID
INTO #MgrPool
FROM #EmpPlan
WHERE Pos1 = 9 AND Term IS NULL AND Hire < @HistStart;

DECLARE @MgrCount INT = (SELECT COUNT(*) FROM #MgrPool);
IF @MgrCount = 0 THROW 50102, N'Немає керівників проектів у пулі.', 1;

SELECT s.n AS ProjectID, s.rCust, s.rCat, s.rPrio, s.rNoun, s.rDom, s.rTeam,
       m.EmployeeID AS ManagerID,
       a.StartDate, a.Dur, b.PlannedEnd, c.IsFinished, d.Status, e.ActualEnd, f.EffEnd
INTO #ProjPlan
FROM #ProjSeed s
JOIN #MgrPool m ON m.rn = s.rMgr % @MgrCount + 1
CROSS APPLY (SELECT StartDate = CASE WHEN s.rPlanned < 3
                                     THEN DATEADD(DAY, 10 + s.rStart % 80, @HistEnd)
                                     ELSE DATEADD(DAY, s.rStart % DATEDIFF(DAY, @HistStart, @ProjStartMax), @HistStart) END,
                    Dur = 30 + s.rDur % 330) a
CROSS APPLY (SELECT PlannedEnd = DATEADD(DAY, a.Dur, a.StartDate)) b
CROSS APPLY (SELECT IsFinished = CASE WHEN s.rPlanned >= 3 AND b.PlannedEnd <= DATEADD(DAY, -30, @HistEnd) THEN 1 ELSE 0 END) c
CROSS APPLY (SELECT Status = CASE WHEN s.rPlanned < 3 THEN 'Planned'
                                  WHEN c.IsFinished = 1 THEN CASE WHEN s.rStatus < 86 THEN 'Completed'
                                                                  WHEN s.rStatus < 94 THEN 'Cancelled' ELSE 'OnHold' END
                                  ELSE CASE WHEN s.rStatus < 88 THEN 'InProgress'
                                            WHEN s.rStatus < 95 THEN 'OnHold' ELSE 'Cancelled' END END) d
CROSS APPLY (SELECT ActualEnd = CASE WHEN d.Status = 'Completed' THEN
                 CASE WHEN DATEADD(DAY, s.rEnd % 81 - 25, b.PlannedEnd) < DATEADD(DAY, 14, a.StartDate) THEN DATEADD(DAY, 14, a.StartDate)
                      WHEN DATEADD(DAY, s.rEnd % 81 - 25, b.PlannedEnd) > @HistEnd THEN @HistEnd
                      ELSE DATEADD(DAY, s.rEnd % 81 - 25, b.PlannedEnd) END END) e
CROSS APPLY (SELECT EffEnd = CASE d.Status
                 WHEN 'Planned'    THEN NULL
                 WHEN 'Completed'  THEN e.ActualEnd
                 WHEN 'InProgress' THEN @HistEnd
                 WHEN 'Cancelled'  THEN DATEADD(DAY, a.Dur * (30 + s.rCancel % 41) / 100, a.StartDate)
                 WHEN 'OnHold'     THEN CASE WHEN c.IsFinished = 1
                                             THEN DATEADD(DAY, a.Dur * (50 + s.rCancel % 40) / 100, a.StartDate)
                                             ELSE DATEADD(DAY, -(s.rHold % 60), @HistEnd) END
                 END) f;

UPDATE #ProjPlan
SET EffEnd = CASE WHEN EffEnd > @HistEnd THEN @HistEnd
                  WHEN EffEnd < DATEADD(DAY, 14, StartDate) THEN DATEADD(DAY, 14, StartDate)
                  ELSE EffEnd END
WHERE EffEnd IS NOT NULL;

INSERT dbo.Projects (ProjectCode, ProjectName, CustomerID, CategoryID, ManagerID, StartDate, PlannedEndDate,
                     ActualEndDate, Budget, ProjectStatus, Priority)
SELECT N'PRJ-' + RIGHT('000000' + CAST(p.ProjectID AS VARCHAR(6)), 6),
       nn.V + N' ' + dm.V,
       1 + CAST(FLOOR(POWER(p.rCust / 10000.0, 2) * 40000) AS INT),   -- частина замовників має багато проектів
       p.rCat % 10 + 1,
       p.ManagerID, p.StartDate, p.PlannedEnd, p.ActualEnd,
       1.00,                                                           -- бюджет уточнюється після звітів
       p.Status, p.rPrio % 5 + 1
FROM #ProjPlan p
JOIN #W nn ON nn.Kind = 'NOUN' AND nn.Idx = p.rNoun % @nNOUN + 1
JOIN #W dm ON dm.Kind = 'DOM'  AND dm.Idx = p.rDom % @nDOM + 1
ORDER BY p.ProjectID;

IF (SELECT MAX(ProjectID) FROM dbo.Projects) <> @Projects
    THROW 50103, N'Ідентифікатори Projects не збігаються з очікуваними.', 1;

/* ---------- 5. Призначення виконавців ---------- */
RAISERROR(N'[5/9] Призначення...', 0, 1) WITH NOWAIT;

-- керівник проекту
INSERT dbo.ProjectAssignments (ProjectID, EmployeeID, ProjectRole, AssignedFrom, AssignedTo, AllocationPercent)
SELECT p.ProjectID, p.ManagerID, N'Керівник проекту', p.StartDate,
       CASE WHEN p.Status = 'InProgress' THEN NULL ELSE p.EffEnd END,
       10 + (p.ProjectID * 7) % 16
FROM #ProjPlan p
WHERE p.Status <> 'Planned'
ORDER BY p.ProjectID;

-- команда: 1-4 випадкових виконавці на проект
SELECT p.ProjectID, p.ManagerID, p.StartDate, p.EffEnd,
       EmployeeID = ABS(CHECKSUM(NEWID()) % 1000000007) % @Employees + 1,
       rA     = ABS(CHECKSUM(NEWID()) % 1000000007) % 15,
       rB     = ABS(CHECKSUM(NEWID()) % 1000000007) % 100,
       rC     = ABS(CHECKSUM(NEWID()) % 1000000007) % 60,
       rAlloc = ABS(CHECKSUM(NEWID()) % 1000000007) % 41
INTO #Slot
FROM #ProjPlan p
JOIN #N k ON k.n <= 1 + p.rTeam % 4
WHERE p.Status <> 'Planned';

SELECT sl.ProjectID, sl.EmployeeID, F.AssignedFrom, T.AssignedTo, sl.rAlloc,
       ROW_NUMBER() OVER (PARTITION BY sl.ProjectID, sl.EmployeeID ORDER BY sl.rA) AS rnk
INTO #Asg
FROM #Slot sl
JOIN #EmpPlan e ON e.EmployeeID = sl.EmployeeID
CROSS APPLY (SELECT AssignedFrom = DATEADD(DAY, sl.rA, CASE WHEN e.Hire > sl.StartDate THEN e.Hire ELSE sl.StartDate END)) F
CROSS APPLY (SELECT To0 = CASE WHEN sl.EffEnd < ISNULL(e.Term, @HistEnd) THEN sl.EffEnd ELSE ISNULL(e.Term, @HistEnd) END) T0
CROSS APPLY (SELECT AssignedTo = CASE WHEN sl.rB < 30 THEN DATEADD(DAY, -sl.rC, T0.To0) ELSE T0.To0 END) T
WHERE sl.EmployeeID <> sl.ManagerID;

INSERT dbo.ProjectAssignments (ProjectID, EmployeeID, ProjectRole, AssignedFrom, AssignedTo, AllocationPercent)
SELECT a.ProjectID, a.EmployeeID, pos.PositionName, a.AssignedFrom,
       CASE WHEN a.AssignedTo = @HistEnd THEN NULL ELSE a.AssignedTo END,
       20 + a.rAlloc
FROM #Asg a
JOIN dbo.EmployeePositions ep ON ep.EmployeeID = a.EmployeeID
                             AND a.AssignedFrom >= ep.ValidFrom
                             AND a.AssignedFrom <= ISNULL(ep.ValidTo, '9999-12-31')
JOIN dbo.Positions pos ON pos.PositionID = ep.PositionID
WHERE a.rnk = 1 AND a.AssignedTo >= DATEADD(DAY, 14, a.AssignedFrom)
ORDER BY a.ProjectID, a.AssignedFrom;

/* ---------- 6. Звіти про роботу (основна таблиця фактів) ---------- */
RAISERROR(N'[6/9] Звіти про роботу (це найдовший крок)...', 0, 1) WITH NOWAIT;

SELECT a.AssignmentID, a.ProjectID, a.EmployeeID, c.d AS ReportDate,
       rType  = ABS(CHECKSUM(NEWID()) % 1000000007) % 100,
       rHours = ABS(CHECKSUM(NEWID()) % 1000000007) % 11,
       rDesc  = ABS(CHECKSUM(NEWID()) % 1000000007) % 100,
       rAppr  = ABS(CHECKSUM(NEWID()) % 1000000007) % 1000
INTO #Rep
FROM dbo.ProjectAssignments a
JOIN #Cal c ON c.IsWork = 1 AND c.d >= a.AssignedFrom AND c.d <= ISNULL(a.AssignedTo, @HistEnd)
WHERE ABS(CHECKSUM(NEWID()) % 1000000007) % 100 < a.AllocationPercent;

;WITH R AS (
    SELECT r.*,
           Hrs = CAST(1 + r.rHours * 0.5 AS DECIMAL(4,2)),
           Run = SUM(1 + r.rHours * 0.5) OVER (PARTITION BY r.EmployeeID, r.ReportDate
                                               ORDER BY r.AssignmentID ROWS UNBOUNDED PRECEDING)
    FROM #Rep r)
INSERT dbo.WorkReports (ProjectID, EmployeeID, WorkTypeID, ReportDate, HoursWorked, HourlyRate, Description, ApprovalStatus)
SELECT R.ProjectID, R.EmployeeID,
       CASE WHEN R.rType < 32 THEN 3  WHEN R.rType < 40 THEN 1  WHEN R.rType < 48 THEN 2  WHEN R.rType < 55 THEN 4
            WHEN R.rType < 69 THEN 5  WHEN R.rType < 75 THEN 6  WHEN R.rType < 82 THEN 7  WHEN R.rType < 86 THEN 8
            WHEN R.rType < 91 THEN 9  WHEN R.rType < 96 THEN 10 WHEN R.rType < 98 THEN 11 ELSE 12 END,
       R.ReportDate, R.Hrs, ep.HourlyRate,
       CASE WHEN R.rDesc < 50 THEN NULL
            WHEN R.rDesc < 60 THEN N'Реалізація функціоналу за завданням'
            WHEN R.rDesc < 70 THEN N'Виправлення дефектів за результатами тестування'
            WHEN R.rDesc < 78 THEN N'Узгодження вимог із замовником'
            WHEN R.rDesc < 86 THEN N'Підготовка технічної документації'
            WHEN R.rDesc < 93 THEN N'Рев''ю коду та оптимізація'
            ELSE N'Налаштування середовища та розгортання' END,
       CASE WHEN R.rAppr < 15 THEN 'Rejected'
            WHEN R.ReportDate > DATEADD(DAY, -30, @HistEnd) AND R.rAppr < 400 THEN 'Pending'
            ELSE 'Approved' END
FROM R
JOIN dbo.EmployeePositions ep ON ep.EmployeeID = R.EmployeeID
                             AND R.ReportDate >= ep.ValidFrom
                             AND R.ReportDate <= ISNULL(ep.ValidTo, '9999-12-31')
WHERE R.Run <= 16
ORDER BY R.ReportDate, R.AssignmentID;

/* ---------- 7. Бюджети проектів (на основі фактичних витрат) ---------- */
RAISERROR(N'[7/9] Бюджети проектів...', 0, 1) WITH NOWAIT;

UPDATE pr
SET Budget = CASE
        WHEN c.Cost IS NULL OR c.Cost < 10000
            THEN CAST(100000 + (pr.ProjectID * 7919) % 1400000 AS DECIMAL(14,2))
        ELSE CAST(ROUND(c.Cost
                        * CASE WHEN pr.ProjectStatus = 'Completed' THEN 1.0
                               ELSE pp.Dur * 1.0 / NULLIF(DATEDIFF(DAY, pp.StartDate, pp.EffEnd), 0) END
                        * (90 + (pr.ProjectID * 37) % 71) / 100.0, -2) AS DECIMAL(14,2))
    END
FROM dbo.Projects pr
JOIN #ProjPlan pp ON pp.ProjectID = pr.ProjectID
LEFT JOIN (SELECT ProjectID, SUM(LineCost) AS Cost
           FROM dbo.WorkReports WHERE ApprovalStatus = 'Approved' GROUP BY ProjectID) c
       ON c.ProjectID = pr.ProjectID;

/* ---------- 8. Рахунки ---------- */
RAISERROR(N'[8/9] Рахунки...', 0, 1) WITH NOWAIT;

SELECT pp.ProjectID, k.n AS Seq,
       IssueDate = CASE WHEN i.IssueRaw > pp.EffEnd THEN pp.EffEnd ELSE i.IssueRaw END,
       Amount    = CAST(ROUND(pr.Budget / cnt.NInv, 2) AS DECIMAL(14,2)),
       rDue  = ABS(CHECKSUM(NEWID()) % 1000000007) % 3,
       rPay  = ABS(CHECKSUM(NEWID()) % 1000000007) % 100,
       rDays = ABS(CHECKSUM(NEWID()) % 1000000007) % 60,
       rPart = ABS(CHECKSUM(NEWID()) % 1000000007) % 50
INTO #InvPlan
FROM #ProjPlan pp
JOIN dbo.Projects pr ON pr.ProjectID = pp.ProjectID
CROSS APPLY (SELECT NInv = 1 + pp.Dur / 90) cnt
JOIN #N k ON k.n <= cnt.NInv
CROSS APPLY (SELECT IssueRaw = DATEADD(DAY, pp.Dur * k.n / cnt.NInv, pp.StartDate)) i
WHERE pp.Status <> 'Planned'
  AND (pp.Status = 'Completed' OR i.IssueRaw <= pp.EffEnd);

INSERT dbo.Invoices (InvoiceNumber, ProjectID, IssueDate, DueDate, Amount, PaidAmount, PaidDate, InvoiceStatus)
SELECT N'INV-' + CAST(YEAR(ip.IssueDate) AS NVARCHAR(4)) + N'-'
         + RIGHT('000000' + CAST(ROW_NUMBER() OVER (ORDER BY ip.IssueDate, ip.ProjectID, ip.Seq) AS VARCHAR(6)), 6),
       ip.ProjectID, ip.IssueDate, d.DueDate, ip.Amount, pay.PaidAmount, pay.PaidDate, st.Status
FROM #InvPlan ip
CROSS APPLY (SELECT DueDate = DATEADD(DAY, CASE ip.rDue WHEN 0 THEN 14 WHEN 1 THEN 30 ELSE 45 END, ip.IssueDate)) d
CROSS APPLY (SELECT PayDate = DATEADD(DAY, 7 + ip.rDays, ip.IssueDate)) pd
CROSS APPLY (SELECT PaidAmount = CASE WHEN ip.rPay >= 98 THEN CAST(0 AS DECIMAL(14,2))
                                      WHEN pd.PayDate > @HistEnd THEN CAST(0 AS DECIMAL(14,2))
                                      WHEN ip.rPay < 82 THEN ip.Amount
                                      WHEN ip.rPay < 90 THEN CAST(ROUND(ip.Amount * (30 + ip.rPart) / 100.0, 2) AS DECIMAL(14,2))
                                      ELSE CAST(0 AS DECIMAL(14,2)) END,
                    PaidDate   = CASE WHEN ip.rPay >= 98 OR pd.PayDate > @HistEnd OR ip.rPay >= 90 THEN NULL
                                      ELSE pd.PayDate END) pay
CROSS APPLY (SELECT Status = CASE WHEN ip.rPay >= 98 THEN 'Cancelled'
                                  WHEN pay.PaidAmount >= ip.Amount THEN 'Paid'
                                  WHEN pay.PaidAmount > 0 THEN 'PartiallyPaid'
                                  WHEN d.DueDate < @HistEnd THEN 'Overdue'
                                  ELSE 'Issued' END) st
ORDER BY ip.IssueDate, ip.ProjectID, ip.Seq;

/* ---------- 9. Статуси замовників ---------- */
RAISERROR(N'[9/9] Статуси замовників...', 0, 1) WITH NOWAIT;

UPDATE c
SET CustomerStatus = CASE WHEN x.LastStart >= DATEADD(YEAR, -2, @HistEnd) OR x.HasOpen = 1 THEN 'Active' ELSE 'Inactive' END
FROM dbo.Customers c
JOIN (SELECT CustomerID, MAX(StartDate) AS LastStart,
             MAX(CASE WHEN ProjectStatus IN ('InProgress','OnHold','Planned') THEN 1 ELSE 0 END) AS HasOpen
      FROM dbo.Projects GROUP BY CustomerID) x ON x.CustomerID = c.CustomerID;

/* ---------- Завершення ---------- */
IF OBJECT_ID(N'dbo.trg_WorkReports_Validate', N'TR') IS NOT NULL ENABLE TRIGGER dbo.trg_WorkReports_Validate ON dbo.WorkReports;
IF OBJECT_ID(N'dbo.trg_EmployeePositions_NoOverlap', N'TR') IS NOT NULL ENABLE TRIGGER dbo.trg_EmployeePositions_NoOverlap ON dbo.EmployeePositions;
IF OBJECT_ID(N'dbo.trg_Invoices_SetStatus', N'TR') IS NOT NULL ENABLE TRIGGER dbo.trg_Invoices_SetStatus ON dbo.Invoices;

DROP TABLE IF EXISTS #N, #Cal, #W, #Cities, #EmpSeed, #EmpPlan, #CustSeed, #ProjSeed, #MgrPool, #ProjPlan, #Slot, #Asg, #Rep, #InvPlan;

SELECT N'ProjectCategories' AS TableName, COUNT_BIG(*) AS Rows FROM dbo.ProjectCategories UNION ALL
SELECT N'WorkTypes',          COUNT_BIG(*) FROM dbo.WorkTypes          UNION ALL
SELECT N'Positions',          COUNT_BIG(*) FROM dbo.Positions          UNION ALL
SELECT N'Customers',          COUNT_BIG(*) FROM dbo.Customers          UNION ALL
SELECT N'Employees',          COUNT_BIG(*) FROM dbo.Employees          UNION ALL
SELECT N'EmployeePositions',  COUNT_BIG(*) FROM dbo.EmployeePositions  UNION ALL
SELECT N'Projects',           COUNT_BIG(*) FROM dbo.Projects           UNION ALL
SELECT N'ProjectAssignments', COUNT_BIG(*) FROM dbo.ProjectAssignments UNION ALL
SELECT N'WorkReports',        COUNT_BIG(*) FROM dbo.WorkReports        UNION ALL
SELECT N'Invoices',           COUNT_BIG(*) FROM dbo.Invoices;

END TRY
BEGIN CATCH
    IF OBJECT_ID(N'dbo.trg_WorkReports_Validate', N'TR') IS NOT NULL ENABLE TRIGGER dbo.trg_WorkReports_Validate ON dbo.WorkReports;
    IF OBJECT_ID(N'dbo.trg_EmployeePositions_NoOverlap', N'TR') IS NOT NULL ENABLE TRIGGER dbo.trg_EmployeePositions_NoOverlap ON dbo.EmployeePositions;
    IF OBJECT_ID(N'dbo.trg_Invoices_SetStatus', N'TR') IS NOT NULL ENABLE TRIGGER dbo.trg_Invoices_SetStatus ON dbo.Invoices;
    THROW;
END CATCH;