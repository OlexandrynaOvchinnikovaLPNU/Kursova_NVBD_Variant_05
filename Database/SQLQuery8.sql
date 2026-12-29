/* Крок 4: індекси.
   ЗАПУСКАТИ ПІСЛЯ генерації даних (швидше завантаження), а для розділу
   "Аналіз продуктивності" заміряти час запитів ДО і ПІСЛЯ цього скрипта. */
USE ProjectsDB;
GO
SELECT OBJECT_NAME(i.object_id) AS TableName, i.name AS IndexName,
       CAST(SUM(s.used_page_count) * 8 / 1024.0 AS DECIMAL(10,1)) AS SizeMB
FROM sys.indexes i
JOIN sys.dm_db_partition_stats s ON s.object_id = i.object_id AND s.index_id = i.index_id
WHERE OBJECTPROPERTY(i.object_id, 'IsUserTable') = 1
GROUP BY i.object_id, i.name
ORDER BY SizeMB DESC;
GO