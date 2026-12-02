SET NOCOUNT ON;
DECLARE @UserName SYSNAME = 'sysjuanito';

-- 1. Generar creación de usuario mapeado al Login
SELECT 
    'IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = ''' + dp.name + ''') ' +
    'CREATE USER ' + QUOTENAME(dp.name) + ' FOR LOGIN ' + QUOTENAME(sp.name) + 
    ISNULL(' WITH DEFAULT_SCHEMA = ' + QUOTENAME(dp.default_schema_name), '') + ';' COLLATE DATABASE_DEFAULT AS [-- Script a ejecutar en db_job]
FROM sys.database_principals dp
JOIN sys.server_principals sp ON dp.sid = sp.sid
WHERE dp.name = @UserName

UNION ALL

-- 2. Generar asignación de Roles de Base de Datos
SELECT 
    'ALTER ROLE ' + QUOTENAME(r.name) + ' ADD MEMBER ' + QUOTENAME(m.name) + ';' COLLATE DATABASE_DEFAULT
FROM sys.database_role_members rm
JOIN sys.database_principals r ON rm.role_principal_id = r.principal_id
JOIN sys.database_principals m ON rm.member_principal_id = m.principal_id
WHERE m.name = @UserName

UNION ALL

-- 3. Generar permisos a nivel de Base de Datos
SELECT 
    (perm.state_desc COLLATE DATABASE_DEFAULT) + ' ' + 
    (perm.permission_name COLLATE DATABASE_DEFAULT) + ' TO ' + 
    QUOTENAME(dp.name) + ';' COLLATE DATABASE_DEFAULT
FROM sys.database_permissions perm
JOIN sys.database_principals dp ON perm.grantee_principal_id = dp.principal_id
WHERE dp.name = @UserName
  AND perm.major_id = 0

UNION ALL

-- 4. Generar permisos a nivel de Esquema
SELECT 
    (perm.state_desc COLLATE DATABASE_DEFAULT) + ' ' + 
    (perm.permission_name COLLATE DATABASE_DEFAULT) + ' ON SCHEMA::' + 
    QUOTENAME(s.name) + ' TO ' + QUOTENAME(dp.name) + ';' COLLATE DATABASE_DEFAULT
FROM sys.database_permissions perm
JOIN sys.database_principals dp ON perm.grantee_principal_id = dp.principal_id
JOIN sys.schemas s ON perm.major_id = s.schema_id
WHERE dp.name = @UserName
  AND perm.class = 3

UNION ALL

-- 5. Generar permisos específicos por Objeto
SELECT 
    (perm.state_desc COLLATE DATABASE_DEFAULT) + ' ' + 
    (perm.permission_name COLLATE DATABASE_DEFAULT) + ' ON ' + 
    QUOTENAME(SCHEMA_NAME(obj.schema_id)) + '.' + QUOTENAME(obj.name) + 
    CASE 
        WHEN perm.minor_id > 0 THEN '(' + QUOTENAME(col.name) + ')'
        ELSE '' 
    END +
    ' TO ' + QUOTENAME(dp.name) + ';' COLLATE DATABASE_DEFAULT
FROM sys.database_permissions perm
JOIN sys.database_principals dp ON perm.grantee_principal_id = dp.principal_id
JOIN sys.objects obj ON perm.major_id = obj.object_id
LEFT JOIN sys.columns col ON perm.major_id = col.object_id AND perm.minor_id = col.column_id
WHERE dp.name = @UserName
  AND perm.class = 1;
