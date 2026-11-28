USE [StudentAttendance];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

/* Allow rerunning the script in the same SSMS query window. */
IF OBJECT_ID('tempdb..#Roster') IS NOT NULL DROP TABLE #Roster;
IF OBJECT_ID('tempdb..#RosterWithoutAttendance') IS NOT NULL DROP TABLE #RosterWithoutAttendance;
IF OBJECT_ID('tempdb..#RosterAfterDeactivation') IS NOT NULL DROP TABLE #RosterAfterDeactivation;

DECLARE @CourseCode NVARCHAR(20) = N'DEMO-DB';
DECLARE @AttendanceDate DATE = '20261101';
DECLARE @CourseID INT;
DECLARE @StudentIDToDeactivate INT;
DECLARE @RosterCount INT;

/* Check that the test course exists. */
SELECT @CourseID = c.CourseID
FROM dbo.Courses AS c
WHERE c.CourseCode = @CourseCode;

IF @CourseID IS NULL
    THROW 51000, 'FAIL: DEMO-DB was not found. Run the seed script first.', 1;

/* Test 1: the seeded course roster should contain 20 active students. */
SELECT
    s.StudentID,
    s.StudentCode,
    s.FullName,
    c.CourseCode,
    c.CourseName,
    a.Status
INTO #Roster
FROM dbo.Courses AS c
INNER JOIN dbo.Enrollments AS e
    ON e.CourseID = c.CourseID
   AND e.IsActive = 1
INNER JOIN dbo.Students AS s
    ON s.StudentID = e.StudentID
LEFT JOIN dbo.Attendance AS a
    ON a.StudentID = s.StudentID
   AND a.CourseID = c.CourseID
   AND a.AttendanceDate = @AttendanceDate
WHERE c.CourseCode = @CourseCode;

SELECT @RosterCount = COUNT(*) FROM #Roster;

IF @RosterCount <> 20
    THROW 51001, 'FAIL: Expected 20 active students in the DEMO-DB roster on 2026-11-01.', 1;

PRINT 'PASS: Test 1 - DEMO-DB roster contains 20 active students.';

/* Test 2: all seeded roster students should have attendance on 2026-11-01. */
IF EXISTS (SELECT 1 FROM #Roster WHERE Status IS NULL)
    THROW 51002, 'FAIL: One or more roster students have no attendance record for 2026-11-01.', 1;

IF EXISTS (SELECT StudentID FROM #Roster GROUP BY StudentID HAVING COUNT(*) > 1)
    THROW 51003, 'FAIL: The roster contains duplicate student rows.', 1;

PRINT 'PASS: Test 2 - Each roster student has one attendance row on the seeded date.';

/* Test 3: LEFT JOIN should preserve the roster when no attendance exists. */
SELECT
    s.StudentID,
    s.StudentCode,
    s.FullName,
    c.CourseCode,
    c.CourseName,
    a.Status
INTO #RosterWithoutAttendance
FROM dbo.Courses AS c
INNER JOIN dbo.Enrollments AS e
    ON e.CourseID = c.CourseID
   AND e.IsActive = 1
INNER JOIN dbo.Students AS s
    ON s.StudentID = e.StudentID
LEFT JOIN dbo.Attendance AS a
    ON a.StudentID = s.StudentID
   AND a.CourseID = c.CourseID
   AND a.AttendanceDate = '20990101'
WHERE c.CourseCode = @CourseCode;

IF (SELECT COUNT(*) FROM #RosterWithoutAttendance) <> 20
    THROW 51004, 'FAIL: The roster should still contain 20 students when attendance is missing.', 1;

IF EXISTS (SELECT 1 FROM #RosterWithoutAttendance WHERE Status IS NOT NULL)
    THROW 51005, 'FAIL: Unexpected attendance was found for the test date 2099-01-01.', 1;

PRINT 'PASS: Test 3 - LEFT JOIN keeps all 20 roster students when no attendance is recorded.';

/* Test 4: temporarily deactivate one enrollment and verify it is excluded. */
SELECT TOP (1) @StudentIDToDeactivate = e.StudentID
FROM dbo.Enrollments AS e
WHERE e.CourseID = @CourseID
  AND e.IsActive = 1
ORDER BY e.StudentID;

IF @StudentIDToDeactivate IS NULL
    THROW 51006, 'FAIL: No active enrollment was available for the inactive-enrollment test.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.Enrollments
    SET IsActive = 0
    WHERE StudentID = @StudentIDToDeactivate
      AND CourseID = @CourseID
      AND IsActive = 1;

    IF @@ROWCOUNT <> 1
        THROW 51007, 'FAIL: Could not temporarily deactivate the selected enrollment.', 1;

    SELECT
        s.StudentID,
        s.StudentCode,
        s.FullName,
        c.CourseCode,
        c.CourseName,
        a.Status
    INTO #RosterAfterDeactivation
    FROM dbo.Courses AS c
    INNER JOIN dbo.Enrollments AS e
        ON e.CourseID = c.CourseID
       AND e.IsActive = 1
    INNER JOIN dbo.Students AS s
        ON s.StudentID = e.StudentID
    LEFT JOIN dbo.Attendance AS a
        ON a.StudentID = s.StudentID
       AND a.CourseID = c.CourseID
       AND a.AttendanceDate = @AttendanceDate
    WHERE c.CourseCode = @CourseCode;

    IF (SELECT COUNT(*) FROM #RosterAfterDeactivation) <> 19
        THROW 51008, 'FAIL: An inactive enrollment was not excluded from the roster.', 1;

    ROLLBACK TRANSACTION;
    PRINT 'PASS: Test 4 - Inactive enrollment is excluded; test changes were rolled back.';
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0
        ROLLBACK TRANSACTION;
    THROW;
END CATCH;

PRINT '==============================================';
PRINT 'ALL PHASE 1 ROSTER TESTS PASSED.';
PRINT '==============================================';

/* Optional: show the roster used by Test 1. */
SELECT StudentCode, FullName, CourseCode, CourseName, Status
FROM #Roster
ORDER BY StudentCode;
