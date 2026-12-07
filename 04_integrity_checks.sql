/* SkillSwap - read-only health checks. Every query should return ZERO rows (or the stated value). */
USE SkillSwapDb;
GO

-- 1) Each wallet balance must equal the sum of its ledger deltas.
SELECT w.Id AS WalletId, w.UserId, w.AvailableCredits, w.HeldCredits,
       ISNULL(SUM(t.AvailableDelta), 0) AS LedgerAvailable, ISNULL(SUM(t.HeldDelta), 0) AS LedgerHeld
FROM dbo.Wallets w
LEFT JOIN dbo.WalletTransactions t ON t.WalletId = w.Id
GROUP BY w.Id, w.UserId, w.AvailableCredits, w.HeldCredits
HAVING w.AvailableCredits <> ISNULL(SUM(t.AvailableDelta), 0)
    OR w.HeldCredits      <> ISNULL(SUM(t.HeldDelta), 0);

-- 2) Held credits must equal the escrow of open sessions (Pending / Accepted / Delivered).
SELECT (SELECT ISNULL(SUM(HeldCredits), 0) FROM dbo.Wallets) AS TotalHeld,
       (SELECT ISNULL(SUM(Credits), 0) FROM dbo.Sessions WHERE Status IN (1, 2, 3)) AS OpenSessionEscrow
WHERE (SELECT ISNULL(SUM(HeldCredits), 0) FROM dbo.Wallets)
   <> (SELECT ISNULL(SUM(Credits), 0) FROM dbo.Sessions WHERE Status IN (1, 2, 3));

-- 3) Credits are never created or destroyed except by welcome credits (5 per user).
SELECT (SELECT ISNULL(SUM(AvailableCredits + HeldCredits), 0) FROM dbo.Wallets) AS CreditsInSystem,
       (SELECT ISNULL(SUM(Amount), 0) FROM dbo.WalletTransactions WHERE Type = 1)  AS WelcomeCreditsGranted
WHERE (SELECT ISNULL(SUM(AvailableCredits + HeldCredits), 0) FROM dbo.Wallets)
   <> (SELECT ISNULL(SUM(Amount), 0) FROM dbo.WalletTransactions WHERE Type = 1);

-- 4) Reviews only exist for completed sessions.
SELECT r.ReviewId, r.SessionId, s.Status
FROM dbo.Reviews r JOIN dbo.Sessions s ON s.Id = r.SessionId
WHERE s.Status <> 4;
GO
