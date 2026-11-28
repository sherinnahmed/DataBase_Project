USE [StudentAttendance];
GO

SELECT
    (SELECT COUNT(*) FROM dbo.Students)    AS Students,
    (SELECT COUNT(*) FROM dbo.Courses)     AS Courses,
    (SELECT COUNT(*) FROM dbo.Enrollments) AS Enrollments,
    (SELECT COUNT(*) FROM dbo.Attendance)  AS Attendance;
GO


DECLARE @Search nvarchar(120) = N'Ahmed';

SELECT s.StudentID, s.StudentCode, s.FullName, s.Email, s.Department, s.[Level]
FROM dbo.Students AS s
WHERE s.StudentCode LIKE N'%' + @Search + N'%'
   OR s.FullName    LIKE N'%' + @Search + N'%'
ORDER BY s.FullName, s.StudentCode;
GO


DECLARE @CourseID int = (SELECT CourseID FROM dbo.Courses WHERE CourseCode = N'DEMO-DB');
DECLARE @Date date = '2026-11-01';

SELECT
    s.StudentID,
    s.StudentCode,
    s.FullName,
    a.AttendanceID,
    a.[Status]          -- NULL = not recorded yet
FROM dbo.Enrollments AS e
JOIN dbo.Students    AS s ON s.StudentID = e.StudentID
LEFT JOIN dbo.Attendance AS a
       ON a.StudentID = e.StudentID
      AND a.CourseID  = e.CourseID
      AND a.AttendanceDate = @Date
WHERE e.CourseID = @CourseID
  AND e.IsActive = 1
ORDER BY s.FullName, s.StudentCode;
GO


DECLARE @StudentID int  = (SELECT StudentID FROM dbo.Students WHERE StudentCode = N'DEMO-S001');
DECLARE @CourseID  int  = NULL;          -- e.g. (SELECT CourseID FROM dbo.Courses WHERE CourseCode = N'DEMO-DB')
DECLARE @From      date = NULL;          -- e.g. '2026-11-01'
DECLARE @To        date = NULL;          -- e.g. '2026-11-04'

SELECT
    a.AttendanceID,
    a.AttendanceDate,
    c.CourseCode,
    c.CourseName,
    a.[Status]
FROM dbo.Attendance AS a
JOIN dbo.Courses    AS c ON c.CourseID = a.CourseID
WHERE a.StudentID = @StudentID
  AND (@CourseID IS NULL OR a.CourseID = @CourseID)
  AND (@From     IS NULL OR a.AttendanceDate >= @From)
  AND (@To       IS NULL OR a.AttendanceDate <= @To)
ORDER BY a.AttendanceDate DESC, c.CourseCode;
GO


DECLARE @StudentID int  = NULL;          -- e.g. (SELECT StudentID FROM dbo.Students WHERE StudentCode = N'DEMO-S001')
DECLARE @CourseID  int  = NULL;
DECLARE @From      date = NULL;
DECLARE @To        date = NULL;

SELECT
    s.StudentID,
    s.StudentCode,
    s.FullName,
    c.CourseCode,
    c.CourseName,
    COUNT(*)                                                          AS TotalSessions,
    SUM(CASE WHEN a.[Status] = 'Present' THEN 1 ELSE 0 END)           AS PresentCount,
    SUM(CASE WHEN a.[Status] = 'Absent'  THEN 1 ELSE 0 END)           AS AbsentCount,
    SUM(CASE WHEN a.[Status] = 'Late'    THEN 1 ELSE 0 END)           AS LateCount,
    CAST(100.0 * SUM(CASE WHEN a.[Status] = 'Present' THEN 1 ELSE 0 END)
          / COUNT(*) AS decimal(5, 2))                                AS PresentPct,
    CAST(100.0 * SUM(CASE WHEN a.[Status] IN ('Present', 'Late') THEN 1 ELSE 0 END)
          / COUNT(*) AS decimal(5, 2))                                AS PresentOrLatePct,
    CAST(100.0 * SUM(CASE WHEN a.[Status] = 'Absent' THEN 1 ELSE 0 END)
          / COUNT(*) AS decimal(5, 2))                                AS AbsentPct
FROM dbo.Attendance AS a
JOIN dbo.Students   AS s ON s.StudentID = a.StudentID
JOIN dbo.Courses    AS c ON c.CourseID  = a.CourseID
WHERE (@StudentID IS NULL OR a.StudentID = @StudentID)
  AND (@CourseID  IS NULL OR a.CourseID  = @CourseID)
  AND (@From      IS NULL OR a.AttendanceDate >= @From)
  AND (@To        IS NULL OR a.AttendanceDate <= @To)
GROUP BY s.StudentID, s.StudentCode, s.FullName, c.CourseID, c.CourseCode, c.CourseName
ORDER BY s.FullName, c.CourseCode;
GO


DECLARE @From date = NULL;
DECLARE @To   date = NULL;

SELECT
    c.CourseID,
    c.CourseCode,
    c.CourseName,
    c.InstructorName,
    COUNT(*)                                                          AS TotalRecords,
    SUM(CASE WHEN a.[Status] = 'Present' THEN 1 ELSE 0 END)           AS PresentCount,
    SUM(CASE WHEN a.[Status] = 'Absent'  THEN 1 ELSE 0 END)           AS AbsentCount,
    SUM(CASE WHEN a.[Status] = 'Late'    THEN 1 ELSE 0 END)           AS LateCount,
    CAST(100.0 * SUM(CASE WHEN a.[Status] = 'Present' THEN 1 ELSE 0 END)
          / COUNT(*) AS decimal(5, 2))                                AS PresentPct,
    CAST(100.0 * SUM(CASE WHEN a.[Status] IN ('Present', 'Late') THEN 1 ELSE 0 END)
          / COUNT(*) AS decimal(5, 2))                                AS PresentOrLatePct,
    CAST(100.0 * SUM(CASE WHEN a.[Status] = 'Absent' THEN 1 ELSE 0 END)
          / COUNT(*) AS decimal(5, 2))                                AS AbsentPct
FROM dbo.Attendance AS a
JOIN dbo.Courses    AS c ON c.CourseID = a.CourseID
WHERE (@From IS NULL OR a.AttendanceDate >= @From)
  AND (@To   IS NULL OR a.AttendanceDate <= @To)
GROUP BY c.CourseID, c.CourseCode, c.CourseName, c.InstructorName
ORDER BY c.CourseCode;
GO


DECLARE @CourseID int = (SELECT CourseID FROM dbo.Courses WHERE CourseCode = N'DEMO-DB');

SELECT
    a.AttendanceDate,
    COUNT(*)                                                AS TotalRecorded,
    SUM(CASE WHEN a.[Status] = 'Present' THEN 1 ELSE 0 END) AS PresentCount,
    SUM(CASE WHEN a.[Status] = 'Absent'  THEN 1 ELSE 0 END) AS AbsentCount,
    SUM(CASE WHEN a.[Status] = 'Late'    THEN 1 ELSE 0 END) AS LateCount
FROM dbo.Attendance AS a
WHERE a.CourseID = @CourseID
GROUP BY a.AttendanceDate
ORDER BY a.AttendanceDate;
GO


DECLARE @Top int = 10;

SELECT TOP (@Top)
    s.StudentID,
    s.StudentCode,
    s.FullName,
    COUNT(*)                                                AS TotalRecords,
    SUM(CASE WHEN a.[Status] = 'Absent' THEN 1 ELSE 0 END)  AS AbsentCount,
    SUM(CASE WHEN a.[Status] = 'Late'   THEN 1 ELSE 0 END)  AS LateCount
FROM dbo.Attendance AS a
JOIN dbo.Students   AS s ON s.StudentID = a.StudentID
GROUP BY s.StudentID, s.StudentCode, s.FullName
ORDER BY AbsentCount DESC, LateCount DESC, s.FullName;
GO


DECLARE @StudentID int     = (SELECT StudentID FROM dbo.Students WHERE StudentCode = N'DEMO-S001');
DECLARE @CourseID  int     = (SELECT CourseID  FROM dbo.Courses  WHERE CourseCode  = N'DEMO-DB');
DECLARE @Date      date    = '2026-11-01';
DECLARE @NewStatus varchar(7) = 'Absent';

DECLARE @OldStatus varchar(7);
DECLARE @Message   nvarchar(200);

SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF NOT EXISTS
(
    SELECT 1
    FROM dbo.Enrollments
    WHERE StudentID = @StudentID AND CourseID = @CourseID AND IsActive = 1
)
BEGIN
    -- TC-05: student is not (or no longer) enrolled in this course
    SET @Message = N'Rejected: the student is not actively enrolled in this course.';
END
ELSE
BEGIN
    SELECT @OldStatus = a.[Status]
    FROM dbo.Attendance AS a WITH (UPDLOCK, HOLDLOCK)
    WHERE a.StudentID = @StudentID
      AND a.CourseID = @CourseID
      AND a.AttendanceDate = @Date;

    IF @OldStatus IS NULL
    BEGIN
        INSERT dbo.Attendance (StudentID, CourseID, AttendanceDate, [Status])
        VALUES (@StudentID, @CourseID, @Date, @NewStatus);

        SET @Message = N'Attendance saved as ' + @NewStatus + N'.';
    END
    ELSE IF @OldStatus = @NewStatus
    BEGIN
        SET @Message = N'Attendance already existed with status ' + @OldStatus + N' - no change.';
    END
    ELSE
    BEGIN
        UPDATE dbo.Attendance
        SET [Status] = @NewStatus
        WHERE StudentID = @StudentID
          AND CourseID = @CourseID
          AND AttendanceDate = @Date;

        SET @Message = N'Attendance already existed - updated from ' + @OldStatus
                     + N' to ' + @NewStatus + N'.';
    END
END

SELECT @Message AS [Message];

ROLLBACK TRANSACTION;   -- DEMO ONLY: use COMMIT TRANSACTION in the real API
GO
