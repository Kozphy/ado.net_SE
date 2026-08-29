-- Idempotent seed for the AdoDataReader console app.
-- Creates the `northwind` database, the `zixsa` login/user, and a `Categories`
-- table matching the connection string in AdoDataReader/appsettings.json.
IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name = 'northwind')
    CREATE DATABASE northwind;
GO
IF NOT EXISTS (SELECT 1 FROM sys.server_principals WHERE name = 'zixsa')
    CREATE LOGIN zixsa WITH PASSWORD = '0270453', CHECK_POLICY = OFF;
GO
USE northwind;
GO
IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = 'zixsa')
    CREATE USER zixsa FOR LOGIN zixsa;
GO
ALTER ROLE db_owner ADD MEMBER zixsa;
GO
IF OBJECT_ID('dbo.Categories', 'U') IS NOT NULL
    DROP TABLE dbo.Categories;
GO
CREATE TABLE dbo.Categories (
    CategoryID   INT IDENTITY(1,1) PRIMARY KEY,
    CategoryName NVARCHAR(15)  NOT NULL,
    Description  NVARCHAR(100) NULL
);
GO
SET IDENTITY_INSERT dbo.Categories ON;
INSERT INTO dbo.Categories (CategoryID, CategoryName, Description) VALUES
    (1, N'Beverages',      N'Soft drinks, coffees, teas, beers, and ales'),
    (2, N'Condiments',     N'Sweet and savory sauces, relishes, spreads, and seasonings'),
    (3, N'Confections',    NULL),
    (4, N'Dairy Products', N'Cheeses'),
    (5, N'Grains/Cereals', NULL);
SET IDENTITY_INSERT dbo.Categories OFF;
GO
