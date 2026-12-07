/* =====================================================================================
   SkillSwap - database schema (SQL Server)
   Mirrors the Entity Framework model in backend/SkillSwap.API/Data/AppDbContext.cs.

   Two ways to create the database - pick ONE:
     A) Let the API create it: run the API in Development (it calls EnsureCreated and adds demo data).
     B) Run this script, then 02_seed_skills.sql and 03_ledger_protection.sql, then start the API.
   ===================================================================================== */
IF DB_ID(N'SkillSwapDb') IS NULL CREATE DATABASE SkillSwapDb;
GO
USE SkillSwapDb;
GO

/* ------------------------------ ASP.NET Core Identity ------------------------------ */
CREATE TABLE dbo.AspNetRoles (
    Id               int IDENTITY(1,1) NOT NULL CONSTRAINT PK_AspNetRoles PRIMARY KEY,
    Name             nvarchar(256) NULL,
    NormalizedName   nvarchar(256) NULL,
    ConcurrencyStamp nvarchar(max) NULL
);
CREATE UNIQUE INDEX RoleNameIndex ON dbo.AspNetRoles (NormalizedName) WHERE NormalizedName IS NOT NULL;

/* Users = Identity user + SkillSwap profile (Auth & Profile module) */
CREATE TABLE dbo.AspNetUsers (
    Id                   int IDENTITY(1,1) NOT NULL CONSTRAINT PK_AspNetUsers PRIMARY KEY,
    FullName             nvarchar(120) NOT NULL,
    Specialty            nvarchar(100) NULL,
    Bio                  nvarchar(500) NULL,
    GitHubUrl            nvarchar(300) NULL,
    PortfolioUrl         nvarchar(300) NULL,
    Availability         nvarchar(500) NOT NULL CONSTRAINT DF_Users_Availability DEFAULT N'',   -- "Mon-Evening,Sat-Morning"
    TrustScore           decimal(5,2)  NOT NULL CONSTRAINT DF_Users_Trust DEFAULT 0,            -- 0.00 - 5.00
    WelcomeCreditGiven   bit           NOT NULL,                                                -- one welcome credit per user
    IsActive             bit           NOT NULL,
    CreatedAt            datetime2     NOT NULL CONSTRAINT DF_Users_CreatedAt DEFAULT GETUTCDATE(),
    UserName             nvarchar(256) NULL,
    NormalizedUserName   nvarchar(256) NULL,
    Email                nvarchar(256) NULL,
    NormalizedEmail      nvarchar(256) NULL,
    EmailConfirmed       bit           NOT NULL,
    PasswordHash         nvarchar(max) NULL,                                                    -- salted hash, never plain text
    SecurityStamp        nvarchar(max) NULL,
    ConcurrencyStamp     nvarchar(max) NULL,
    PhoneNumber          nvarchar(max) NULL,
    PhoneNumberConfirmed bit           NOT NULL,
    TwoFactorEnabled     bit           NOT NULL,
    LockoutEnd           datetimeoffset NULL,
    LockoutEnabled       bit           NOT NULL,
    AccessFailedCount    int           NOT NULL
);
CREATE INDEX EmailIndex ON dbo.AspNetUsers (NormalizedEmail);
CREATE UNIQUE INDEX UserNameIndex ON dbo.AspNetUsers (NormalizedUserName) WHERE NormalizedUserName IS NOT NULL;

CREATE TABLE dbo.AspNetRoleClaims (
    Id         int IDENTITY(1,1) NOT NULL CONSTRAINT PK_AspNetRoleClaims PRIMARY KEY,
    RoleId     int NOT NULL CONSTRAINT FK_AspNetRoleClaims_Roles REFERENCES dbo.AspNetRoles(Id) ON DELETE CASCADE,
    ClaimType  nvarchar(max) NULL,
    ClaimValue nvarchar(max) NULL
);
CREATE INDEX IX_AspNetRoleClaims_RoleId ON dbo.AspNetRoleClaims (RoleId);

CREATE TABLE dbo.AspNetUserClaims (
    Id         int IDENTITY(1,1) NOT NULL CONSTRAINT PK_AspNetUserClaims PRIMARY KEY,
    UserId     int NOT NULL CONSTRAINT FK_AspNetUserClaims_Users REFERENCES dbo.AspNetUsers(Id) ON DELETE CASCADE,
    ClaimType  nvarchar(max) NULL,
    ClaimValue nvarchar(max) NULL
);
CREATE INDEX IX_AspNetUserClaims_UserId ON dbo.AspNetUserClaims (UserId);

CREATE TABLE dbo.AspNetUserLogins (
    LoginProvider       nvarchar(450) NOT NULL,
    ProviderKey         nvarchar(450) NOT NULL,
    ProviderDisplayName nvarchar(max) NULL,
    UserId              int NOT NULL CONSTRAINT FK_AspNetUserLogins_Users REFERENCES dbo.AspNetUsers(Id) ON DELETE CASCADE,
    CONSTRAINT PK_AspNetUserLogins PRIMARY KEY (LoginProvider, ProviderKey)
);
CREATE INDEX IX_AspNetUserLogins_UserId ON dbo.AspNetUserLogins (UserId);

CREATE TABLE dbo.AspNetUserRoles (
    UserId int NOT NULL CONSTRAINT FK_AspNetUserRoles_Users REFERENCES dbo.AspNetUsers(Id) ON DELETE CASCADE,
    RoleId int NOT NULL CONSTRAINT FK_AspNetUserRoles_Roles REFERENCES dbo.AspNetRoles(Id) ON DELETE CASCADE,
    CONSTRAINT PK_AspNetUserRoles PRIMARY KEY (UserId, RoleId)
);
CREATE INDEX IX_AspNetUserRoles_RoleId ON dbo.AspNetUserRoles (RoleId);

CREATE TABLE dbo.AspNetUserTokens (
    UserId        int NOT NULL CONSTRAINT FK_AspNetUserTokens_Users REFERENCES dbo.AspNetUsers(Id) ON DELETE CASCADE,
    LoginProvider nvarchar(450) NOT NULL,
    Name          nvarchar(450) NOT NULL,
    Value         nvarchar(max) NULL,
    CONSTRAINT PK_AspNetUserTokens PRIMARY KEY (UserId, LoginProvider, Name)
);

/* ------------------------------ Skills & matching ------------------------------ */
CREATE TABLE dbo.Skills (
    SkillId  int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Skills PRIMARY KEY,
    Name     nvarchar(100) NOT NULL,
    Category nvarchar(60)  NOT NULL
);
CREATE UNIQUE INDEX IX_Skills_Name ON dbo.Skills (Name);

CREATE TABLE dbo.UserSkills (
    UserId     int     NOT NULL CONSTRAINT FK_UserSkills_Users  REFERENCES dbo.AspNetUsers(Id) ON DELETE CASCADE,
    SkillId    int     NOT NULL CONSTRAINT FK_UserSkills_Skills REFERENCES dbo.Skills(SkillId) ON DELETE CASCADE,
    Direction  tinyint NOT NULL,                                   -- 1 = Offer, 2 = Need
    Level      tinyint NOT NULL,                                   -- 1 Beginner, 2 Intermediate, 3 Advanced
    IsVerified bit     NOT NULL CONSTRAINT DF_UserSkills_Verified DEFAULT 0,
    CONSTRAINT PK_UserSkills PRIMARY KEY (UserId, SkillId, Direction)
);
CREATE INDEX IX_UserSkills_SkillId_Direction_Level ON dbo.UserSkills (SkillId, Direction, Level);

/* ------------------------------ Sessions ------------------------------ */
CREATE TABLE dbo.Sessions (
    Id            int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Sessions PRIMARY KEY,
    LearnerId     int NOT NULL CONSTRAINT FK_Sessions_Learner REFERENCES dbo.AspNetUsers(Id),
    MentorId      int NOT NULL CONSTRAINT FK_Sessions_Mentor  REFERENCES dbo.AspNetUsers(Id),
    SkillId       int NOT NULL CONSTRAINT FK_Sessions_Skill   REFERENCES dbo.Skills(SkillId),
    LearningGoal  nvarchar(500) NOT NULL,
    Status        tinyint   NOT NULL,   -- 1 Pending, 2 Accepted, 3 Delivered, 4 Completed, 5 Rejected, 6 Cancelled, 7 Expired
    Credits       int       NOT NULL,   -- escrow amount (1 credit = 1 hour)
    CreatedAt     datetime2 NOT NULL,
    ExpiresAt     datetime2 NULL,       -- pending requests expire after 72h
    AcceptedAt    datetime2 NULL,
    DeliveredAt   datetime2 NULL,       -- auto-release 72h after this moment
    CompletedAt   datetime2 NULL,
    CancelledById int       NULL,
    RowVersion    rowversion NOT NULL,
    CONSTRAINT CK_Sessions_NotSelf CHECK ([MentorId] <> [LearnerId])
);
CREATE INDEX IX_Sessions_LearnerId_Status ON dbo.Sessions (LearnerId, Status);
CREATE INDEX IX_Sessions_MentorId_Status  ON dbo.Sessions (MentorId, Status);
CREATE INDEX IX_Sessions_Status_ExpiresAt ON dbo.Sessions (Status, ExpiresAt);
CREATE INDEX IX_Sessions_SkillId          ON dbo.Sessions (SkillId);

/* ------------------------------ Wallet (escrow) + append-only ledger ------------------------------ */
CREATE TABLE dbo.Wallets (
    Id               int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Wallets PRIMARY KEY,
    UserId           int NOT NULL CONSTRAINT FK_Wallets_Users REFERENCES dbo.AspNetUsers(Id) ON DELETE CASCADE,
    AvailableCredits int NOT NULL,
    HeldCredits      int NOT NULL,
    CreatedAt        datetime2 NOT NULL,
    RowVersion       rowversion NOT NULL,          -- optimistic concurrency: no double-spending
    CONSTRAINT CK_Wallets_Available CHECK ([AvailableCredits] >= 0),
    CONSTRAINT CK_Wallets_Held      CHECK ([HeldCredits] >= 0)
);
CREATE UNIQUE INDEX IX_Wallets_UserId ON dbo.Wallets (UserId);

CREATE TABLE dbo.WalletTransactions (
    Id                    int IDENTITY(1,1) NOT NULL CONSTRAINT PK_WalletTransactions PRIMARY KEY,
    WalletId              int NOT NULL CONSTRAINT FK_WalletTransactions_Wallets  REFERENCES dbo.Wallets(Id) ON DELETE CASCADE,
    SessionId             int NULL     CONSTRAINT FK_WalletTransactions_Sessions REFERENCES dbo.Sessions(Id),
    Type                  tinyint NOT NULL,         -- 1 WelcomeCredit, 2 Hold, 3 Release, 4 Refund
    Amount                int NOT NULL,
    AvailableDelta        int NOT NULL,
    HeldDelta             int NOT NULL,
    AvailableBalanceAfter int NOT NULL,
    HeldBalanceAfter      int NOT NULL,
    ReferenceKey          nvarchar(100) NOT NULL,   -- idempotency key, e.g. hold:12
    Description           nvarchar(300) NOT NULL,
    CreatedAt             datetime2 NOT NULL
);
CREATE UNIQUE INDEX IX_WalletTransactions_ReferenceKey ON dbo.WalletTransactions (ReferenceKey);
CREATE INDEX IX_WalletTransactions_WalletId_CreatedAt ON dbo.WalletTransactions (WalletId, CreatedAt);
CREATE INDEX IX_WalletTransactions_SessionId ON dbo.WalletTransactions (SessionId);

/* ------------------------------ Notifications ------------------------------ */
CREATE TABLE dbo.Notifications (
    Id        int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Notifications PRIMARY KEY,
    UserId    int NOT NULL CONSTRAINT FK_Notifications_Users REFERENCES dbo.AspNetUsers(Id) ON DELETE CASCADE,
    Title     nvarchar(150) NOT NULL,
    Message   nvarchar(500) NOT NULL,
    Url       nvarchar(200) NULL,
    IsRead    bit NOT NULL,
    CreatedAt datetime2 NOT NULL
);
CREATE INDEX IX_Notifications_UserId_IsRead ON dbo.Notifications (UserId, IsRead);

/* ------------------------------ Learning plans & deliverables ------------------------------ */
CREATE TABLE dbo.LearningPlans (
    PlanId    int IDENTITY(1,1) NOT NULL CONSTRAINT PK_LearningPlans PRIMARY KEY,
    SessionId int NOT NULL CONSTRAINT FK_LearningPlans_Sessions REFERENCES dbo.Sessions(Id),
    MentorId  int NOT NULL CONSTRAINT FK_LearningPlans_Mentor   REFERENCES dbo.AspNetUsers(Id),
    LearnerId int NOT NULL CONSTRAINT FK_LearningPlans_Learner  REFERENCES dbo.AspNetUsers(Id),
    SkillId   int NOT NULL CONSTRAINT FK_LearningPlans_Skills   REFERENCES dbo.Skills(SkillId),
    Goal      nvarchar(500) NOT NULL,
    Status    tinyint NOT NULL,                      -- 0 Draft, 1 Approved, 2 Completed, 3 Cancelled
    CreatedAt datetime2 NOT NULL CONSTRAINT DF_LearningPlans_CreatedAt DEFAULT GETUTCDATE()
);
CREATE UNIQUE INDEX IX_LearningPlans_SessionId ON dbo.LearningPlans (SessionId);
CREATE INDEX IX_LearningPlans_MentorId  ON dbo.LearningPlans (MentorId);
CREATE INDEX IX_LearningPlans_LearnerId ON dbo.LearningPlans (LearnerId);
CREATE INDEX IX_LearningPlans_SkillId   ON dbo.LearningPlans (SkillId);

CREATE TABLE dbo.PlanItems (
    PlanItemId      int IDENTITY(1,1) NOT NULL CONSTRAINT PK_PlanItems PRIMARY KEY,
    PlanId          int NOT NULL CONSTRAINT FK_PlanItems_Plans REFERENCES dbo.LearningPlans(PlanId) ON DELETE CASCADE,
    SequenceNo      int NOT NULL,
    Title           nvarchar(150) NOT NULL,
    ExpectedOutcome nvarchar(500) NOT NULL,
    IsDone          bit NOT NULL,
    DoneAt          datetime2 NULL
);
CREATE UNIQUE INDEX IX_PlanItems_PlanId_SequenceNo ON dbo.PlanItems (PlanId, SequenceNo);

CREATE TABLE dbo.Deliverables (
    DeliverableId  int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Deliverables PRIMARY KEY,
    SessionId      int NOT NULL CONSTRAINT FK_Deliverables_Sessions REFERENCES dbo.Sessions(Id),
    SubmittedById  int NOT NULL CONSTRAINT FK_Deliverables_Users    REFERENCES dbo.AspNetUsers(Id),
    Url            nvarchar(500) NULL,
    Note           nvarchar(500) NULL,
    FileName       nvarchar(260) NULL,
    StoredFileName nvarchar(100) NULL,
    FileSize       bigint NULL,
    SubmittedAt    datetime2 NOT NULL CONSTRAINT DF_Deliverables_SubmittedAt DEFAULT GETUTCDATE()
);
CREATE INDEX IX_Deliverables_SessionId     ON dbo.Deliverables (SessionId);
CREATE INDEX IX_Deliverables_SubmittedById ON dbo.Deliverables (SubmittedById);

/* ------------------------------ Reviews ------------------------------ */
CREATE TABLE dbo.Reviews (
    ReviewId        int IDENTITY(1,1) NOT NULL CONSTRAINT PK_Reviews PRIMARY KEY,
    SessionId       int NOT NULL CONSTRAINT FK_Reviews_Sessions  REFERENCES dbo.Sessions(Id),
    ReviewerId      int NOT NULL CONSTRAINT FK_Reviews_Reviewer  REFERENCES dbo.AspNetUsers(Id),
    RevieweeId      int NOT NULL CONSTRAINT FK_Reviews_Reviewee  REFERENCES dbo.AspNetUsers(Id),
    Usefulness      int NOT NULL,
    Communication   int NOT NULL,
    Preparation     int NOT NULL,
    ContentCoverage int NOT NULL,
    Rating          decimal(3,2) NOT NULL,            -- average of the four scores
    Comment         nvarchar(1000) NOT NULL,
    CreatedAt       datetime2 NOT NULL CONSTRAINT DF_Reviews_CreatedAt DEFAULT GETUTCDATE(),
    CONSTRAINT CK_Reviews_Rating CHECK ([Rating] BETWEEN 1 AND 5)
);
CREATE UNIQUE INDEX IX_Reviews_SessionId_ReviewerId ON dbo.Reviews (SessionId, ReviewerId);   -- BR4: one review per reviewer
CREATE INDEX IX_Reviews_ReviewerId ON dbo.Reviews (ReviewerId);
CREATE INDEX IX_Reviews_RevieweeId ON dbo.Reviews (RevieweeId);
GO
