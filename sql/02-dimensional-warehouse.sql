USE UniversityPerformanceDB;
GO

/*========================================================
  1. CREATE SCHEMA
========================================================*/

IF NOT EXISTS (
    SELECT 1 FROM sys.schemas WHERE name = 'DW'
)
    EXEC('CREATE SCHEMA DW');
GO


/*========================================================
  2. DROP OLD DW TABLES
========================================================*/

DROP VIEW IF EXISTS DW.vw_StudentVLE_Aggregated;
GO

DROP TABLE IF EXISTS DW.FactStudentPerformance;
DROP TABLE IF EXISTS DW.FactAssessment;
DROP TABLE IF EXISTS DW.FactStudentVLE;
GO

DROP TABLE IF EXISTS DW.DimStudentCourse;
DROP TABLE IF EXISTS DW.DimAssessment;
DROP TABLE IF EXISTS DW.DimVLE;
DROP TABLE IF EXISTS DW.DimRelativeDate;
GO


/*========================================================
  3. DIM STUDENT COURSE
========================================================*/

CREATE TABLE DW.DimStudentCourse (
    StudentCourseKey INT IDENTITY(1,1) PRIMARY KEY,
    id_student INT NOT NULL,
    code_module VARCHAR(10) NOT NULL,
    code_presentation VARCHAR(10) NOT NULL,
    module_presentation_length INT,
    gender VARCHAR(10),
    region VARCHAR(100),
    highest_education VARCHAR(100),
    imd_band VARCHAR(30),
    age_band VARCHAR(20),
    num_of_prev_attempts INT,
    studied_credits INT,
    disability VARCHAR(10),
    final_result VARCHAR(20),
    date_registration INT,
    date_unregistration INT,

    UNIQUE (id_student, code_module, code_presentation)
);

INSERT INTO DW.DimStudentCourse (
    id_student,
    code_module,
    code_presentation,
    module_presentation_length,
    gender,
    region,
    highest_education,
    imd_band,
    age_band,
    num_of_prev_attempts,
    studied_credits,
    disability,
    final_result,
    date_registration,
    date_unregistration
)

SELECT
    SI.id_student,
    SI.code_module,
    SI.code_presentation,
    C.module_presentation_length,
    SI.gender,
    SI.region,
    SI.highest_education,
    SI.imd_band,
    SI.age_band,
    SI.num_of_prev_attempts,
    SI.studied_credits,
    SI.disability,
    SI.final_result,
    SR.date_registration,
    SR.date_unregistration

FROM dbo.StudentInfo SI

INNER JOIN dbo.StudentRegistration SR
    ON SI.id_student = SR.id_student
    AND SI.code_module = SR.code_module
    AND SI.code_presentation = SR.code_presentation

LEFT JOIN dbo.Courses C
    ON SI.code_module = C.code_module
    AND SI.code_presentation = C.code_presentation;
GO


/*========================================================
  4. DIM ASSESSMENT
========================================================*/

CREATE TABLE DW.DimAssessment (
    AssessmentKey INT IDENTITY(1,1) PRIMARY KEY,
    id_assessment INT NOT NULL UNIQUE,
    code_module VARCHAR(10) NOT NULL,
    code_presentation VARCHAR(10) NOT NULL,
    assessment_type VARCHAR(20),
    assessment_date INT,
    weight DECIMAL(5,2)
);

INSERT INTO DW.DimAssessment (
    id_assessment,
    code_module,
    code_presentation,
    assessment_type,
    assessment_date,
    weight
)

SELECT
    id_assessment,
    code_module,
    code_presentation,
    assessment_type,
    date,
    weight
FROM dbo.Assessments;
GO


/*========================================================
  5. DIM VLE
========================================================*/

CREATE TABLE DW.DimVLE (
    VLEKey INT IDENTITY(1,1) PRIMARY KEY,
    id_site INT NOT NULL,
    code_module VARCHAR(10) NOT NULL,
    code_presentation VARCHAR(10) NOT NULL,
    activity_type VARCHAR(50),
    week_from INT,
    week_to INT,

    UNIQUE (id_site, code_module, code_presentation)
);

INSERT INTO DW.DimVLE (
    id_site,
    code_module,
    code_presentation,
    activity_type,
    week_from,
    week_to
)

SELECT
    id_site,
    code_module,
    code_presentation,
    activity_type,
    week_from,
    week_to
FROM dbo.VLE;
GO


/*========================================================
  6. DIM RELATIVE DATE
========================================================*/

CREATE TABLE DW.DimRelativeDate (
    RelativeDateKey INT PRIMARY KEY,
    RelativeDay INT NOT NULL,
    DayDescription VARCHAR(50) NOT NULL
);

WITH AllRelativeDays AS (

    SELECT [date] AS RelativeDay
    FROM dbo.StudentVLE

    UNION

    SELECT [date]
    FROM dbo.Assessments

    UNION

    SELECT date_submitted
    FROM dbo.StudentAssessment

    UNION

    SELECT date_registration
    FROM dbo.StudentRegistration

    UNION

    SELECT date_unregistration
    FROM dbo.StudentRegistration

    UNION

    SELECT -1
)

INSERT INTO DW.DimRelativeDate (
    RelativeDateKey,
    RelativeDay,
    DayDescription
)

SELECT DISTINCT
    RelativeDay,
    RelativeDay,

    CASE
        WHEN RelativeDay = -1
            THEN 'Unknown / Not Submitted'
        ELSE CONCAT('Relative Day ', RelativeDay)
    END

FROM AllRelativeDays
WHERE RelativeDay IS NOT NULL;
GO


/*========================================================
  7. ONE FACT TABLE
  FACT STUDENT PERFORMANCE
========================================================*/

CREATE TABLE DW.FactStudentPerformance (

    FactKey BIGINT IDENTITY(1,1) PRIMARY KEY,

    -- Dimension Foreign Keys
    StudentCourseKey INT NOT NULL,
    AssessmentKey INT NULL,
    VLEKey INT NULL,

    EventDateKey INT NOT NULL,
    AssessmentDateKey INT NULL,

    -- Event Classification
    EventType VARCHAR(20) NOT NULL,

    -- Student Information
    id_student INT NOT NULL,
    id_assessment INT NULL,
    id_site INT NULL,

    code_module VARCHAR(10) NOT NULL,
    code_presentation VARCHAR(10) NOT NULL,

    -- Assessment Measures
    date_submitted INT NULL,
    is_banked BIT NULL,
    score DECIMAL(5,2) NULL,
    HasScore INT NULL,
    LateSubmission INT NULL,

    -- VLE Measures
    activity_date INT NULL,
    sum_click BIGINT NULL,

    /*--------------------------------
      FOREIGN KEY RELATIONSHIPS
    --------------------------------*/

    CONSTRAINT FK_FSP_StudentCourse
        FOREIGN KEY (StudentCourseKey)
        REFERENCES DW.DimStudentCourse(StudentCourseKey),

    CONSTRAINT FK_FSP_Assessment
        FOREIGN KEY (AssessmentKey)
        REFERENCES DW.DimAssessment(AssessmentKey),

    CONSTRAINT FK_FSP_VLE
        FOREIGN KEY (VLEKey)
        REFERENCES DW.DimVLE(VLEKey),

    CONSTRAINT FK_FSP_EventDate
        FOREIGN KEY (EventDateKey)
        REFERENCES DW.DimRelativeDate(RelativeDateKey),

    CONSTRAINT FK_FSP_AssessmentDate
        FOREIGN KEY (AssessmentDateKey)
        REFERENCES DW.DimRelativeDate(RelativeDateKey),

    /*--------------------------------
      EVENT TYPE VALIDATION
    --------------------------------*/

    CONSTRAINT CK_FSP_EventType
        CHECK (
            (
                EventType = 'Assessment'
                AND AssessmentKey IS NOT NULL
                AND VLEKey IS NULL
            )
            OR
            (
                EventType = 'VLE'
                AND VLEKey IS NOT NULL
                AND AssessmentKey IS NULL
            )
        )
);
GO


/*========================================================
  8. LOAD ASSESSMENT DATA
========================================================*/

INSERT INTO DW.FactStudentPerformance (

    StudentCourseKey,
    AssessmentKey,
    VLEKey,

    EventDateKey,
    AssessmentDateKey,

    EventType,

    id_student,
    id_assessment,
    id_site,

    code_module,
    code_presentation,

    date_submitted,
    is_banked,
    score,
    HasScore,
    LateSubmission
)

SELECT

    SC.StudentCourseKey,
    DA.AssessmentKey,
    NULL,

    ISNULL(SA.date_submitted, -1),
    ISNULL(DA.assessment_date, -1),

    'Assessment',

    SA.id_student,
    SA.id_assessment,
    NULL,

    A.code_module,
    A.code_presentation,

    SA.date_submitted,
    SA.is_banked,
    SA.score,
    SA.HasScore,
    SA.LateSubmission

FROM dbo.StudentAssessment SA

INNER JOIN dbo.Assessments A
    ON SA.id_assessment = A.id_assessment

INNER JOIN DW.DimAssessment DA
    ON SA.id_assessment = DA.id_assessment

INNER JOIN DW.DimStudentCourse SC
    ON SA.id_student = SC.id_student
    AND A.code_module = SC.code_module
    AND A.code_presentation = SC.code_presentation;
GO


/*========================================================
  9. LOAD VLE DATA INTO THE SAME FACT TABLE
========================================================*/

INSERT INTO DW.FactStudentPerformance (

    StudentCourseKey,
    AssessmentKey,
    VLEKey,

    EventDateKey,
    AssessmentDateKey,

    EventType,

    id_student,
    id_assessment,
    id_site,

    code_module,
    code_presentation,

    activity_date,
    sum_click
)

SELECT

    SC.StudentCourseKey,
    NULL,
    V.VLEKey,

    ISNULL(SV.[date], -1),
    NULL,

    'VLE',

    SV.id_student,
    NULL,
    SV.id_site,

    SV.code_module,
    SV.code_presentation,

    SV.[date],
    SV.sum_click

FROM dbo.StudentVLE SV

INNER JOIN DW.DimStudentCourse SC
    ON SV.id_student = SC.id_student
    AND SV.code_module = SC.code_module
    AND SV.code_presentation = SC.code_presentation

INNER JOIN DW.DimVLE V
    ON SV.id_site = V.id_site
    AND SV.code_module = V.code_module
    AND SV.code_presentation = V.code_presentation;
GO