/* SkillSwap - BR3: the wallet ledger is append-only.
   This trigger blocks UPDATE and DELETE on dbo.WalletTransactions at the database level
   (the API also refuses to change ledger rows). Safe to run more than once. */
USE SkillSwapDb;
GO
CREATE OR ALTER TRIGGER dbo.TR_WalletTransactions_AppendOnly
ON dbo.WalletTransactions
INSTEAD OF UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    RAISERROR (N'WalletTransactions is append-only: rows cannot be updated or deleted.', 16, 1);
END
GO
