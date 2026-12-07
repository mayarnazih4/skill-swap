/* SkillSwap - DEV ONLY: drops the whole database so it can be recreated.
   Run this in SSMS / Azure Data Studio (connect to master or any DB), then run 01 -> 03. */
USE master;
GO
IF DB_ID(N'SkillSwapDb') IS NOT NULL
BEGIN
    ALTER DATABASE SkillSwapDb SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE SkillSwapDb;
END
GO
