USE [StudentAttendance];
GO

SET NOCOUNT ON;
SET XACT_ABORT ON;

DECLARE @Passed INT = 0;
DECLARE @DemoStudentCount INT;
DECLARE @DemoCourseCount INT;
DECLARE @DemoEnrollmentCount INT;
DECLARE @DemoAttendanceCount INT;
DECLARE @CourseID INT;
DECLARE @StudentID INT;
DECLARE @AttendanceDate DATE;
DECLARE @CaughtError INT;
DECLARE @TestCode NVARCHAR(20);
DECLARE @TestEmail NVARCHAR(100);
DECLARE @TestFullName NVARCHAR(100);
DECLARE @Search NVARCHAR(100);

PRINT 'Starting Student Attendance Management System database tests...';

/* Test 1: Demo seed counts. */
SELECT @DemoStudentCount = COUNT(*)
FROM dbo.Students
WHERE StudentCode LIKE N'DEMO-S%';

SELECT @DemoCourseCount = COUNT(*)
FROM dbo.Courses
WHERE CourseCode LIKE N'DEMO-%';

SELECT @DemoEnrollmentCount = COUNT(*)
FROM dbo.Enrollments AS e
INNER JOIN dbo.Students AS s ON s.StudentID = e.StudentID
INNER JOIN dbo.Courses AS c ON c.CourseID = e.CourseID
WHERE s.StudentCode LIKE N'DEMO-S%'
  AND c.CourseCode LIKE N'DEMO-%';

SELECT @DemoAttendanceCount = COUNT(*)
FROM dbo.Attendance AS a
INNER JOIN dbo.Students AS s ON s.StudentID = a.StudentID
INNER JOIN dbo.Courses AS c ON c.CourseID = a.CourseID
WHERE s.StudentCode LIKE N'DEMO-S%'
  AND c.CourseCode LIKE N'DEMO-%'
  AND a.AttendanceDate >= '20261101'
  AND a.AttendanceDate <= '20261104';

IF @DemoStudentCount <> 50 OR @DemoCourseCount <> 5
   OR @DemoEnrollmentCount <> 100 OR @DemoAttendanceCount <> 400
    THROW 51100, 'FAIL Test 1: Demo seed counts do not match the expected values.', 1;

SET @Passed += 1;
PRINT 'PASS Test 1: Demo seed has 50 students, 5 courses, 100 enrollments, and 400 attendance rows.';

/* Test 2: Each demo course should have 20 active demo students. */
IF EXISTS
(
    SELECT c.CourseID
    FROM dbo.Courses AS c
    LEFT JOIN
    (
        SELECT e.CourseID, COUNT(DISTINCT e.StudentID) AS ActiveStudentCount
        FROM dbo.Enrollments AS e
        INNER JOIN dbo.Students AS s ON s.StudentID = e.StudentID
        WHERE e.IsActive = 1
          AND s.StudentCode LIKE N'DEMO-S%'
        GROUP BY e.CourseID
    ) AS roster ON roster.CourseID = c.CourseID
    WHERE c.CourseCode LIKE N'DEMO-%'
      AND ISNULL(roster.ActiveStudentCount, 0) <> 20
)
    THROW 51101, 'FAIL Test 2: Every demo course should have 20 active demo students.', 1;

SET @Passed += 1;
PRINT 'PASS Test 2: Every demo course has 20 active enrolled students.';

/* Test 3: Student search by StudentCode (FR-01). */
SET @Search = N'DEMO-S001';

IF NOT EXISTS
(
    SELECT 1
    FROM dbo.Students
    WHERE StudentCode LIKE N'%' + @Search + N'%'
       OR FullName LIKE N'%' + @Search + N'%'
)
    THROW 51102, 'FAIL Test 3: Student search did not find DEMO-S001.', 1;

SET @Passed += 1;
PRINT 'PASS Test 3: Student search finds DEMO-S001 by student code.';

/* Test 4: Attendance history for DEMO-S001 (TC-06 support). */
SELECT @StudentID = StudentID
FROM dbo.Students
WHERE StudentCode = N'DEMO-S001';

IF @StudentID IS NULL
    THROW 51103, 'FAIL Test 4: DEMO-S001 was not found.', 1;

IF
(
    SELECT COUNT(*)
    FROM dbo.Attendance
    WHERE StudentID = @StudentID
      AND AttendanceDate >= '20261101'
      AND AttendanceDate <= '20261104'
) <> 8
    THROW 51104, 'FAIL Test 4: DEMO-S001 should have 8 attendance-history rows.', 1;

SET @Passed += 1;
PRINT 'PASS Test 4: DEMO-S001 has 8 attendance-history rows across the seeded dates.';

/* Test 5: Course report counts and percentages source data. */
IF EXISTS
(
    SELECT c.CourseID
    FROM dbo.Courses AS c
    INNER JOIN dbo.Attendance AS a ON a.CourseID = c.CourseID
    INNER JOIN dbo.Students AS s ON s.StudentID = a.StudentID
    WHERE c.CourseCode LIKE N'DEMO-%'
      AND s.StudentCode LIKE N'DEMO-S%'
      AND a.AttendanceDate >= '20261101'
      AND a.AttendanceDate <= '20261104'
    GROUP BY c.CourseID
    HAVING COUNT(*) <> 80
        OR SUM(CASE WHEN a.Status = 'Present' THEN 1 ELSE 0 END) <> 56
        OR SUM(CASE WHEN a.Status = 'Absent' THEN 1 ELSE 0 END) <> 16
        OR SUM(CASE WHEN a.Status = 'Late' THEN 1 ELSE 0 END) <> 8
)
    THROW 51105, 'FAIL Test 5: A course report does not match the expected attendance distribution.', 1;

SET @Passed += 1;
PRINT 'PASS Test 5: Course reports match 80 total, 56 Present, 16 Absent, and 8 Late.';

/* Test 6: Student report should show 4 sessions for each of DEMO-S001's courses. */
IF
(
    SELECT COUNT(*)
    FROM
    (
        SELECT a.CourseID
        FROM dbo.Attendance AS a
        WHERE a.StudentID = @StudentID
          AND a.AttendanceDate >= '20261101'
          AND a.AttendanceDate <= '20261104'
        GROUP BY a.CourseID
        HAVING COUNT(*) = 4
           AND SUM(CASE WHEN a.Status IN ('Present', 'Absent', 'Late') THEN 1 ELSE 0 END) = 4
    ) AS student_course_summary
) <> 2
    THROW 51106, 'FAIL Test 6: DEMO-S001 should have two course summaries with four sessions each.', 1;

SET @Passed += 1;
PRINT 'PASS Test 6: Student attendance report has two course summaries with four sessions each.';

/* Test 7: Daily report for DEMO-DB on 2026-11-01 should contain 20 records. */
SELECT @CourseID = CourseID
FROM dbo.Courses
WHERE CourseCode = N'DEMO-DB';

IF @CourseID IS NULL
    THROW 51107, 'FAIL Test 7: DEMO-DB was not found.', 1;

IF
(
    SELECT COUNT(*)
    FROM dbo.Attendance
    WHERE CourseID = @CourseID
      AND AttendanceDate = '20261101'
) <> 20
    THROW 51108, 'FAIL Test 7: DEMO-DB should have 20 attendance records on 2026-11-01.', 1;

SET @Passed += 1;
PRINT 'PASS Test 7: DEMO-DB daily report has 20 attendance records on 2026-11-01.';

/* Test 8: TC-01 - A new student can be created. The test row is rolled back. */
SET @TestCode = N'T8-' + LEFT(REPLACE(CONVERT(NVARCHAR(36), NEWID()), N'-', N''), 12);
SET @TestEmail = @TestCode + N'@example.local';
SET @TestFullName = N'T8 Temporary Test Student';

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Students (StudentCode, FullName, Email, Department, Level)
    VALUES (@TestCode, @TestFullName, @TestEmail, N'T8-Test', 1);

    IF NOT EXISTS (SELECT 1 FROM dbo.Students WHERE StudentCode = @TestCode)
        THROW 51109, 'FAIL Test 8: Newly inserted student could not be found.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

IF EXISTS (SELECT 1 FROM dbo.Students WHERE StudentCode = @TestCode)
    THROW 51110, 'FAIL Test 8: Temporary student row was not rolled back.', 1;

SET @Passed += 1;
PRINT 'PASS Test 8 (TC-01 database check): A new student can be inserted; test row was rolled back.';

/* Test 9: TC-02 - Duplicate StudentCode must be rejected. */
SELECT TOP (1) @TestCode = StudentCode
FROM dbo.Students
WHERE StudentCode LIKE N'DEMO-S%'
ORDER BY StudentCode;

SET @CaughtError = 0;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Students (StudentCode, FullName, Email, Department, Level)
    VALUES (@TestCode, N'Duplicate Code Test', N'duplicate@example.local', N'T8-Test', 1);

    ROLLBACK TRANSACTION;
    THROW 51111, 'FAIL Test 9: The database accepted a duplicate StudentCode.', 1;
END TRY
BEGIN CATCH
    SET @CaughtError = ERROR_NUMBER();
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF @CaughtError NOT IN (2601, 2627) THROW;
END CATCH;

SET @Passed += 1;
PRINT 'PASS Test 9 (TC-02): Duplicate StudentCode is rejected by the UNIQUE constraint.';

/* Test 10: TC-03 - A student can be enrolled in a course they are not in yet.
            The test enrollment is rolled back. */
SELECT TOP (1)
    @StudentID = s.StudentID,
    @CourseID = c.CourseID
FROM dbo.Students AS s
CROSS JOIN dbo.Courses AS c
WHERE s.StudentCode LIKE N'DEMO-S%'
  AND c.CourseCode LIKE N'DEMO-%'
  AND NOT EXISTS
  (
      SELECT 1
      FROM dbo.Enrollments AS e
      WHERE e.StudentID = s.StudentID
        AND e.CourseID = c.CourseID
  )
ORDER BY s.StudentID, c.CourseID;

IF @StudentID IS NULL OR @CourseID IS NULL
    THROW 51112, 'FAIL Test 10: No unused student/course pair was available for the enrollment test.', 1;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Enrollments (StudentID, CourseID, IsActive)
    VALUES (@StudentID, @CourseID, 1);

    IF NOT EXISTS
    (
        SELECT 1 FROM dbo.Enrollments
        WHERE StudentID = @StudentID AND CourseID = @CourseID AND IsActive = 1
    )
        THROW 51113, 'FAIL Test 10: New enrollment could not be found.', 1;

    ROLLBACK TRANSACTION;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    THROW;
END CATCH;

SET @Passed += 1;
PRINT 'PASS Test 10 (TC-03 database check): A new enrollment can be created; test row was rolled back.';

/* Test 11: TC-04 database layer - duplicate attendance key must be rejected.
            The UI/API upsert and its user message require a separate manual test. */
SET @CaughtError = 0;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Attendance (StudentID, CourseID, AttendanceDate, Status)
    SELECT TOP (1) StudentID, CourseID, AttendanceDate, Status
    FROM dbo.Attendance
    WHERE AttendanceDate >= '20261101'
      AND AttendanceDate <= '20261104';

    ROLLBACK TRANSACTION;
    THROW 51114, 'FAIL Test 11: The database accepted a duplicate attendance record.', 1;
END TRY
BEGIN CATCH
    SET @CaughtError = ERROR_NUMBER();
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF @CaughtError NOT IN (2601, 2627) THROW;
END CATCH;

SET @Passed += 1;
PRINT 'PASS Test 11 (TC-04 database check): Duplicate attendance key is rejected.';

/* Test 12: TC-05 - Attendance for a student/course pair with no enrollment is rejected. */
SELECT TOP (1)
    @StudentID = s.StudentID,
    @CourseID = c.CourseID
FROM dbo.Students AS s
CROSS JOIN dbo.Courses AS c
WHERE s.StudentCode LIKE N'DEMO-S%'
  AND c.CourseCode LIKE N'DEMO-%'
  AND NOT EXISTS
  (
      SELECT 1
      FROM dbo.Enrollments AS e
      WHERE e.StudentID = s.StudentID
        AND e.CourseID = c.CourseID
  )
ORDER BY s.StudentID, c.CourseID;

IF @StudentID IS NULL OR @CourseID IS NULL
    THROW 51115, 'FAIL Test 12: No un-enrolled student/course pair was available.', 1;

SET @CaughtError = 0;

BEGIN TRY
    BEGIN TRANSACTION;

    INSERT INTO dbo.Attendance (StudentID, CourseID, AttendanceDate, Status)
    VALUES (@StudentID, @CourseID, '20991230', 'Present');

    ROLLBACK TRANSACTION;
    THROW 51116, 'FAIL Test 12: Attendance was accepted without an enrollment.', 1;
END TRY
BEGIN CATCH
    SET @CaughtError = ERROR_NUMBER();
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF @CaughtError <> 547 THROW;
END CATCH;

SET @Passed += 1;
PRINT 'PASS Test 12 (TC-05): Attendance without a matching enrollment is rejected.';

/* Test 13: Extra rule - attendance is also rejected for an inactive enrollment. */
SELECT TOP (1)
    @StudentID = e.StudentID,
    @CourseID = e.CourseID
FROM dbo.Enrollments AS e
WHERE e.IsActive = 1
ORDER BY e.EnrollmentID;

IF @StudentID IS NULL OR @CourseID IS NULL
    THROW 51117, 'FAIL Test 13: No active enrollment was available for the trigger test.', 1;

SET @CaughtError = 0;

BEGIN TRY
    BEGIN TRANSACTION;

    UPDATE dbo.Enrollments
    SET IsActive = 0
    WHERE StudentID = @StudentID
      AND CourseID = @CourseID;

    INSERT INTO dbo.Attendance (StudentID, CourseID, AttendanceDate, Status)
    VALUES (@StudentID, @CourseID, '20991231', 'Present');

    ROLLBACK TRANSACTION;
    THROW 51118, 'FAIL Test 13: Attendance was accepted for an inactive enrollment.', 1;
END TRY
BEGIN CATCH
    SET @CaughtError = ERROR_NUMBER();
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF @CaughtError <> 50001 THROW;
END CATCH;

SET @Passed += 1;
PRINT 'PASS Test 13: Attendance trigger blocks inactive enrollments.';

/* Test 14: TC-07 - A student with attendance/enrollment records cannot be deleted. */
SELECT TOP (1) @StudentID = s.StudentID
FROM dbo.Students AS s
INNER JOIN dbo.Attendance AS a ON a.StudentID = s.StudentID
WHERE s.StudentCode LIKE N'DEMO-S%'
ORDER BY s.StudentID;

IF @StudentID IS NULL
    THROW 51119, 'FAIL Test 14: No demo student with attendance was available.', 1;

SET @CaughtError = 0;

BEGIN TRY
    BEGIN TRANSACTION;

    DELETE FROM dbo.Students WHERE StudentID = @StudentID;

    ROLLBACK TRANSACTION;
    THROW 51120, 'FAIL Test 14: The database allowed deletion of a student with related records.', 1;
END TRY
BEGIN CATCH
    SET @CaughtError = ERROR_NUMBER();
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF @CaughtError <> 547 THROW;
END CATCH;

SET @Passed += 1;
PRINT 'PASS Test 14 (TC-07 database check): Student deletion is blocked by foreign keys.';

/* Test 15: Extra rule - a course with related enrollments cannot be deleted. */
SELECT TOP (1) @CourseID = c.CourseID
FROM dbo.Courses AS c
INNER JOIN dbo.Enrollments AS e ON e.CourseID = c.CourseID
WHERE c.CourseCode LIKE N'DEMO-%'
ORDER BY c.CourseID;

IF @CourseID IS NULL
    THROW 51121, 'FAIL Test 15: No demo course with an enrollment was available.', 1;

SET @CaughtError = 0;

BEGIN TRY
    BEGIN TRANSACTION;

    DELETE FROM dbo.Courses WHERE CourseID = @CourseID;

    ROLLBACK TRANSACTION;
    THROW 51122, 'FAIL Test 15: The database allowed deletion of a course with related enrollments.', 1;
END TRY
BEGIN CATCH
    SET @CaughtError = ERROR_NUMBER();
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    IF @CaughtError <> 547 THROW;
END CATCH;

SET @Passed += 1;
PRINT 'PASS Test 15: Course deletion is blocked by foreign keys.';

PRINT '----------------------------------------------';
PRINT CONCAT('ALL DATABASE TESTS PASSED: ', @Passed, ' / 15');
PRINT '----------------------------------------------';

SELECT
    @Passed AS PassedTests,
    15 AS TotalTests,
    CAST(100.0 * @Passed / 15 AS DECIMAL(5,2)) AS PassPercentage;
