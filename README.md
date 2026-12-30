# Курсова робота: «Надвеликі бази даних» — Варіант 5 «Виконання проектів»

Розробка та аналіз надвеликої бази даних для проєктної ІТ-організації на платформі **Microsoft SQL Server**: операційна база → ETL (SSIS) → сховище даних (схема «зірка») → OLAP-куб (SSAS Multidimensional) → аналітичні звіти (SSRS).

> **Автор:**Овчіннікова О.А, група ПМ-43  
> **Викладач:** Любінський Б.Б
> 
> **Відео-презентація:** [[посилання на YouTube]  ](https://youtu.be/n9BL5r3koF0)


## Стек і середовище
| Компонент | Версія |
|---|---|
| Microsoft SQL Server (Database Engine) | 2025 (17.0.1000.7), Developer |
| SQL Server Management Studio | 22 |
| Visual Studio + SSDT (SSIS, SSAS Multidimensional, SSRS) | 2022-сумісні розширення |
| Сервер звітів | Power BI Report Server 15.0 (Developer) |

## Архітектура
| Рівень | База / об’єкт | Опис |
|---|---|---|
| OLTP | `ProjectsDB` | 11 таблиць у 3НФ, 13 FK, 26 CHECK, 10 UNIQUE, 16 індексів, 3 тригери, 2 функції, 4 процедури |
| ETL | `ProjectsETL` (SSIS) | 3 пакети: Master, Dimensions, Facts; інкрементальне завантаження, SCD Type 1/2, логування, аудит |
| DW | `ProjectsDW` | Схема «зірка»: 6 вимірів, 3 таблиці фактів, службова схема `etl` |
| OLAP | `ProjectsCube` (SSAS) | 6 вимірів, 6 груп мір, MDX-обчислення, 3 KPI, 6 партицій, агрегації, 3 перспективи |
| Звіти | `ProjectsReports` (SSRS) | 5 звітів + підзвіт, параметри п’яти типів, дашборд, drill-down, підписка |

### ER-діаграма операційної бази
![ER](Documentation/images/er_diagram.png)

### Схема сховища даних
![Зірка](Documentation/images/dw_star_schema.png)

## Обсяги даних (історія 01.10.2021 – 30.09.2026)
| Таблиця | Записів | Вимога варіанта |
|---|---|---|
| Customers (довідник) | 100 000 | ≥ 100 000 |
| Employees | 600 | — |
| Projects | 5 500 | ≥ 5 000 |
| WorkReports | 607 254 | ≥ 500 000 |
| Invoices | 12 757 | — |
| Salaries | 27 223 | — |

Дані згенеровано власним скриптом T-SQL (`DataGeneration/GENERATE_DATA.sql`) з урахуванням бізнес-правил; персональних даних немає.

## Структура репозиторію
```
├── README.md
├── Documentation/     записка (PDF), діаграми, зображення
├── Database/          створення БД, таблиць, обмежень, індексів, тригерів, процедур, тести
├── DataGeneration/    генерація й верифікація даних, нарахування зарплати, резервна копія
├── DataWarehouse/     сховище ProjectsDW, вимір дат, перевірка ETL
├── SSIS_Projects/     проєкт ProjectsETL (.dtsx) + інструкція збірки
├── SSAS_Projects/     проєкт ProjectsCube, MDX-обчислення та тестові запити
└── SSRS_Projects/     проєкт ProjectsReports (.rdl)
```

## Як відтворити (порядок виконання)
1. **База:** `Database/CREATE_DATABASE.sql` → `CREATE_TABLES.sql` → `CREATE_CONSTRAINTS.sql`.
2. **Дані:** `DataGeneration/GENERATE_DATA.sql` (один пакет, кілька хвилин) → `Database/CREATE_INDEXES.sql` → `CREATE_TRIGGERS.sql` → `CREATE_PROCEDURES.sql` → `DataGeneration/GENERATE_SALARIES.sql` → `VERIFY_DATA.sql`.
3. **Сховище:** `DataWarehouse/CREATE_DW.sql` → `POPULATE_DIMDATE.sql`.
4. **ETL:** відкрити `SSIS_Projects/ProjectsETL`, у менеджерах підключень вказати свій сервер (`OLTP` → `ProjectsDB`, `DW` → `ProjectsDW`; шифрування Mandatory + Trust Server Certificate), запустити `00_Master_ETL.dtsx` (змінна `LoadMode` = `Full` або `Incremental`). Перевірка: `DataWarehouse/VERIFY_DW.sql`.
5. **Куб:** відкрити `SSAS_Projects/ProjectsCube`, у джерелі даних вказати свій сервер, у властивостях проєкту — свій екземпляр SSAS (Multidimensional), розгорнути й обробити (Process Full). Службовому обліковому запису SSAS потрібна роль `db_datareader` у `ProjectsDW`. Обчислення MDX: `SSAS_Projects/CubeCalculations.mdx`, тести: `MDX_Tests.mdx`.
6. **Звіти:** відкрити `SSRS_Projects/ProjectsReports`, у спільному джерелі даних вказати сервер, розгорнути на сервер звітів і налаштувати облікові дані джерела на сервері.

> Паролі та рядки підключення з обліковими даними в репозиторій не включено; їх треба вказати локально.

## Основні результати
- Завантаження 647 тис. рядків фактів у режимі Full триває близько 15 секунд; кількості та контрольні суми збігаються з джерелом (`VERIFY_DW.sql`).
- Індекси зменшили кількість логічних читань типових запитів на 13–84 %.
- На повторних запитах куб відповідає за 2–6 мс (SQL: 74–107 мс); на холодному кеші куб повільніший (≈ 290 мс проти 98–150 мс) — докладний аналіз у записці.
- Фінансовий дашборд 2025 року: виставлено 744,2 млн грн, оплачено 652,1 млн, частка оплат 87,6 %, маржа 48,9 %.

## Скріншоти
| | |
|---|---|
| ![ETL](Documentation/images/etl_master.png) | ![Cube](Documentation/images/cube_browser.png) |
| Головний пакет ETL | Куб у браузері |
| ![Report](Documentation/images/report_projects.png) | ![Dashboard](Documentation/images/report_dashboard.png) |
| Звіт про проєкти | Фінансовий дашборд |


## Тестування
- `Database/TEST_CONSTRAINTS.sql` — 9 тестів обмежень і тригерів.
- `DataGeneration/VERIFY_DATA.sql` — обсяги, діапазон дат і 7 перевірок бізнес-правил.
- `DataWarehouse/VERIFY_DW.sql` — збіг джерела та сховища, перевірка SCD Type 2.
- `SSAS_Projects/MDX_Tests.mdx` — запити часової аналітики, рейтингів і KPI.
