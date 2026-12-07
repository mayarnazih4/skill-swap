/* SkillSwap - skill catalog (idempotent). Run after 01_schema.sql.
   Demo users and demo sessions are created by the API itself in Development (they need password hashes). */
USE SkillSwapDb;
GO
INSERT INTO dbo.Skills (Name, Category)
SELECT v.Name, v.Category
FROM (VALUES
    (N'C#', N'Development'), (N'SQL', N'Development'), (N'Python', N'Development'),
    (N'JavaScript', N'Development'), (N'React', N'Development'), (N'ASP.NET Core', N'Development'),
    (N'Git', N'Development'), (N'TypeScript', N'Development'), (N'Docker', N'Development'), (N'Linux', N'Development'),
    (N'UI/UX Design', N'Design'), (N'Figma', N'Design'), (N'Photoshop', N'Design'), (N'Illustrator', N'Design'),
    (N'English', N'Languages'), (N'German', N'Languages'), (N'French', N'Languages'), (N'Arabic', N'Languages'),
    (N'Excel', N'Business'), (N'Marketing', N'Business'), (N'Public Speaking', N'Business'),
    (N'Project Management', N'Business'), (N'Data Analysis', N'Business'),
    (N'Guitar', N'Music'), (N'Piano', N'Music'),
    (N'Video Editing', N'Creative'), (N'Photography', N'Creative'),
    (N'Calculus', N'Math & Science'), (N'Statistics', N'Math & Science'), (N'Machine Learning', N'Math & Science')
) AS v (Name, Category)
WHERE NOT EXISTS (SELECT 1 FROM dbo.Skills s WHERE s.Name = v.Name);
GO
