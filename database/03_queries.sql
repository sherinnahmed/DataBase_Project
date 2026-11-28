USE [StudentAttendance];
GO

/* ---------------------------------------------------------------------
   0. Quick row counts
   Expected on a fresh seed: 50 / 5 / 100 / 400
   --------------------------------------------------------------------- */
SELECT
    (SELECT COUNT(*) FROM dbo.Students)    AS Students,
    (SELECT COUNT(*) FROM dbo.Courses)     AS Courses,
    (SELECT COUNT(*) FROM dbo.Enrollments) AS Enrollments,
    (SELECT COUNT(*) FROM dbo.Attendance)  AS Attendance;
GO

/* ---------------------------------------------------------------------
   1. Search students by name or student code (FR-01)
   Note for the API: escape %, _ and [ in the search text before LIKE.
   --------------------------------------------------------------------- */
DECLARE @Search nvarchar(120) = N'Ahmed';

SELECT s.StudentID, s.StudentCode, s.FullName, s.Email, s.Department, s.[Level]
FROM dbo.Students AS s
WHERE s.StudentCode LIKE N'%' + @Search + N'%'
   OR s.FullName    LIKE N'%' + @Search + N'%'
ORDER BY s.FullName, s.StudentCode;
GO

/* ---------------------------------------------------------------------
   2. Course roster for a date (Attendance screen)
   Shows ONLY actively enrolled students. Status is NULL when attendance
   has not been recorded yet for that date.
   Seed example: DEMO-DB on 2026-11-01 returns 20 students.
   For a date with no attendance records, the same active students remain
   in the roster and Status is NULL (not recorded yet).
   --------------------------------------------------------------------- */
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

/* ---------------------------------------------------------------------
   3. Attendance history with filters (FR-06)
   Set @CourseID / @From / @To to NULL to remove that filter.
   Seed example: DEMO-S001 has 8 records (2 courses x 4 dates).
   --------------------------------------------------------------------- */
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

/* ---------------------------------------------------------------------
   4. Student attendance summary per course (FR-07, TC-06)
   Recommended overall attendance rate:
     PresentOrLatePct = (Present + Late) / Total
       Late is counted as attended because the student attended the session.
   PresentPct = Present / Total (on-time attendance only).
   AbsentPct  = Absent / Total.
   Both attendance measures are kept visible so lateness is not hidden.
   Filters: NULL = no filter. Seed example: DEMO-S001 / DEMO-DB has
   4 sessions, all Present (100.00 %).
   --------------------------------------------------------------------- */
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

/* ---------------------------------------------------------------------
   5. Course summary (FR-07)
   Recommended overall attendance rate counts Present + Late:
   every course has 80 records = 56 Present, 16 Absent, 8 Late
   (70.00 % on-time, 80.00 % attended including late, 20.00 % absent).
   --------------------------------------------------------------------- */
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

/* ---------------------------------------------------------------------
   6. Daily summary for one course (FR-07)
   One row per date: how many were Present / Absent / Late.
   --------------------------------------------------------------------- */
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

/* ---------------------------------------------------------------------
   7. Students with the most absences / lates (FR-07)
   --------------------------------------------------------------------- */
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

/* ---------------------------------------------------------------------
   8. Save attendance - update on duplicate (FR-05, TC-04, TC-05)
   Reference logic for the attendance API (T6). The decision is locked:
   if a record already exists for the same student + course + date, UPDATE
   it and return a message; do not insert a second row.
   This block is a DEMO: it ends with ROLLBACK, so nothing is saved.
   In the API, replace ROLLBACK with COMMIT (and use the real parameters).
   Status is case-sensitive: only 'Present', 'Absent' or 'Late' are valid.
   Seed example: DEMO-S001 / DEMO-DB / 2026-11-01 is 'Present', so saving
   'Absent' returns: "Attendance already existed - updated from Present to Absent."
   --------------------------------------------------------------------- */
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
