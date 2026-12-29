/* Резервна копія згенерованих даних (етап 2.3). Запустити після GENERATE_DATA (і бажано після GENERATE_SALARIES). */
USE master;
GO
DECLARE @path NVARCHAR(4000) = CAST(SERVERPROPERTY('InstanceDefaultBackupPath') AS NVARCHAR(4000));
DECLARE @file NVARCHAR(4000) = @path + N'\ProjectsDB_after_generation.bak';
PRINT N'Файл копії: ' + @file;
BACKUP DATABASE ProjectsDB TO DISK = @file WITH INIT, COMPRESSION, STATS = 10;
GO