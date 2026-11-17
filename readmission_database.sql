/* =====================================================================
   HOSPITAL READMISSIONS - DATABASE MANAGEMENT
   SQL Server (SSMS)
   Group 1 Capstone

   Run order:
     PART 0  Create database
     PART 1  (Import the two CSV files with the SSMS wizard first - see notes)
     PART 2  Create relational tables (PK, FK, CHECK constraints)
     PART 3  Clean + load data from staging tables
     PART 4  Validation checks
     PART 5  Analysis queries (JOIN, GROUP BY, RANK, CTE)
     PART 6  View for Power BI (optional)

   Staging table names assumed:
     dbo.stg_HRRP      <- HRRP CSV
     dbo.stg_Medicare  <- Medicare Inpatient by Provider CSV
   If your import wizard named columns differently, adjust the
   bracketed names in PART 3.
   ===================================================================== */


/* =====================================================================
   PART 0: CREATE DATABASE
   ===================================================================== */
-- Using existing database CAPSTONE (CSVs already imported there)
USE CAPSTONE;
GO


/* =====================================================================
   PART 1: IMPORT CSV FILES (do this in SSMS, not with code)
   ---------------------------------------------------------------------
   Right-click CAPSTONE > Tasks > Import Flat File
     File 1 -> table name: stg_HRRP
     File 2 -> table name: stg_Medicare
   On "Modify Columns":
     - HRRP: set EVERY column to nvarchar(255)  ("N/A" text breaks numbers)
     - Medicare: set Rndrng_Prvdr_CCN, Rndrng_Prvdr_Zip5,
       Rndrng_Prvdr_State_FIPS to nvarchar(50) (keeps leading zeros)
     - Tick "Allow Nulls" for all columns
   ===================================================================== */


/* =====================================================================
   PART 2: CREATE RELATIONAL TABLES
   ===================================================================== */

-- Drop in reverse dependency order (safe re-run)
DROP TABLE IF EXISTS dbo.Readmission_Measure;
DROP TABLE IF EXISTS dbo.Medicare_Profile;
DROP TABLE IF EXISTS dbo.Condition;
DROP TABLE IF EXISTS dbo.Hospital;
GO

-- 1) Hospital: one row per hospital
CREATE TABLE dbo.Hospital (
    CCN             CHAR(6)        NOT NULL PRIMARY KEY,
    Hospital_Name   NVARCHAR(200)  NULL,
    Street          NVARCHAR(200)  NULL,
    City            NVARCHAR(100)  NULL,
    Zip5            CHAR(5)        NULL,
    State           CHAR(2)        NOT NULL,
    State_FIPS      CHAR(2)        NULL,
    RUCA_Code       TINYINT        NULL,
    RUCA_Desc       NVARCHAR(300)  NULL,
    Rural_Urban_Group AS (
        CASE
            WHEN RUCA_Code BETWEEN 1 AND 3 THEN 'Urban'
            WHEN RUCA_Code BETWEEN 4 AND 6 THEN 'Micropolitan'
            WHEN RUCA_Code BETWEEN 7 AND 10 THEN 'Small Town / Rural'
        END
    ),
    CONSTRAINT CK_Hospital_RUCA CHECK (RUCA_Code BETWEEN 1 AND 10)
);

-- 2) Condition: lookup table for the 6 HRRP measures
CREATE TABLE dbo.Condition (
    Condition_ID    TINYINT        NOT NULL PRIMARY KEY,
    Measure_Code    VARCHAR(30)    NOT NULL UNIQUE,
    Condition_Name  NVARCHAR(50)   NOT NULL,
    Condition_Type  VARCHAR(10)    NOT NULL,
    CONSTRAINT CK_Condition_Type CHECK (Condition_Type IN ('Medical', 'Surgical'))
);

-- 3) Readmission_Measure: one row per hospital per condition per period
CREATE TABLE dbo.Readmission_Measure (
    CCN                         CHAR(6)        NOT NULL,
    Condition_ID                TINYINT        NOT NULL,
    Start_Date                  DATE           NOT NULL,
    End_Date                    DATE           NOT NULL,
    Number_of_Discharges        INT            NULL,
    Number_of_Readmissions      INT            NULL,
    Excess_Readmission_Ratio    DECIMAL(6,4)   NULL,
    Predicted_Readmission_Rate  DECIMAL(7,4)   NULL,
    Expected_Readmission_Rate   DECIMAL(7,4)   NULL,
    Footnote                    VARCHAR(20)    NULL,
    Data_Status                 VARCHAR(25)    NOT NULL,
    CONSTRAINT PK_Readmission PRIMARY KEY (CCN, Condition_ID, Start_Date),
    CONSTRAINT FK_Readmission_Hospital  FOREIGN KEY (CCN)          REFERENCES dbo.Hospital(CCN),
    CONSTRAINT FK_Readmission_Condition FOREIGN KEY (Condition_ID) REFERENCES dbo.Condition(Condition_ID),
    CONSTRAINT CK_ERR_NonNegative   CHECK (Excess_Readmission_Ratio >= 0),
    CONSTRAINT CK_Predicted_Range   CHECK (Predicted_Readmission_Rate BETWEEN 0 AND 100),
    CONSTRAINT CK_Expected_Range    CHECK (Expected_Readmission_Rate  BETWEEN 0 AND 100),
    CONSTRAINT CK_Discharges        CHECK (Number_of_Discharges >= 0),
    CONSTRAINT CK_Readmits_LE_Disch CHECK (Number_of_Readmissions <= Number_of_Discharges),
    CONSTRAINT CK_Dates             CHECK (End_Date > Start_Date),
    CONSTRAINT CK_Data_Status       CHECK (Data_Status IN ('Reported', 'Too Few to Report', 'Missing/Unavailable'))
);

-- 4) Medicare_Profile: one row per hospital (1:1 with Hospital)
CREATE TABLE dbo.Medicare_Profile (
    CCN                     CHAR(6)        NOT NULL PRIMARY KEY,
    Tot_Benes               INT            NULL,
    Tot_Submtd_Cvrd_Chrg    DECIMAL(18,2)  NULL,
    Tot_Pymt_Amt            DECIMAL(18,2)  NULL,
    Tot_Mdcr_Pymt_Amt       DECIMAL(18,2)  NULL,
    Tot_Dschrgs             INT            NULL,
    Tot_Cvrd_Days           INT            NULL,
    Tot_Days                INT            NULL,
    Bene_Avg_Age            DECIMAL(6,2)   NULL,
    Bene_Age_LT_65_Cnt      INT            NULL,
    Bene_Age_65_74_Cnt      INT            NULL,
    Bene_Age_75_84_Cnt      INT            NULL,
    Bene_Age_GT_84_Cnt      INT            NULL,
    Bene_Feml_Cnt           INT            NULL,
    Bene_Male_Cnt           INT            NULL,
    Bene_Dual_Cnt           INT            NULL,
    Bene_Ndual_Cnt          INT            NULL,
    Pct_COPD                DECIMAL(6,4)   NULL,
    Pct_Heart_Failure       DECIMAL(6,4)   NULL,
    Pct_CKD                 DECIMAL(6,4)   NULL,
    Pct_Diabetes            DECIMAL(6,4)   NULL,
    Pct_Ischemic_Heart      DECIMAL(6,4)   NULL,
    Pct_Stroke_TIA          DECIMAL(6,4)   NULL,
    Pct_Afib                DECIMAL(6,4)   NULL,
    Pct_Dementia            DECIMAL(6,4)   NULL,
    Pct_Depression          DECIMAL(6,4)   NULL,
    Bene_Avg_Risk_Scre      DECIMAL(6,4)   NULL,
    -- Derived (computed) columns used in analysis
    Dual_Eligible_Pct    AS (CAST(Bene_Dual_Cnt AS DECIMAL(10,4)) / NULLIF(Tot_Benes, 0)),
    Pymt_Per_Discharge   AS (Tot_Pymt_Amt / NULLIF(Tot_Dschrgs, 0)),
    Avg_Length_of_Stay   AS (CAST(Tot_Days AS DECIMAL(10,2)) / NULLIF(Tot_Dschrgs, 0)),
    CONSTRAINT FK_Medicare_Hospital FOREIGN KEY (CCN) REFERENCES dbo.Hospital(CCN),
    CONSTRAINT CK_Risk_Score CHECK (Bene_Avg_Risk_Scre >= 0)
);
GO


/* =====================================================================
   PART 3: CLEAN + LOAD
   Cleaning techniques shown:
     - RIGHT('000000' + id, 6)  -> pads CCN to 6 chars (SQL Server has no LPAD)
     - NULLIF(col, 'N/A')       -> turns text placeholders into NULL
     - TRY_CAST(... AS type)    -> safe type conversion (bad values become NULL)
   ===================================================================== */

-- 3-0) Clear tables first so PART 3 can be re-run safely
DELETE FROM dbo.Readmission_Measure;
DELETE FROM dbo.Medicare_Profile;
DELETE FROM dbo.Hospital;
DELETE FROM dbo.Condition;

-- 3a) Condition lookup (static values)
INSERT INTO dbo.Condition (Condition_ID, Measure_Code, Condition_Name, Condition_Type) VALUES
(1, 'READM-30-AMI-HRRP',      'Heart Attack (AMI)',     'Medical'),
(2, 'READM-30-HF-HRRP',       'Heart Failure',          'Medical'),
(3, 'READM-30-PN-HRRP',       'Pneumonia',              'Medical'),
(4, 'READM-30-COPD-HRRP',     'COPD',                   'Medical'),
(5, 'READM-30-CABG-HRRP',     'Bypass Surgery (CABG)',  'Surgical'),
(6, 'READM-30-HIP-KNEE-HRRP', 'Hip/Knee Replacement',   'Surgical');

-- 3b) Hospital: from Medicare file (has name, address, RUCA)
INSERT INTO dbo.Hospital (CCN, Hospital_Name, Street, City, Zip5, State, State_FIPS, RUCA_Code, RUCA_Desc)
SELECT
    RIGHT('000000' + LTRIM(RTRIM(CAST(Rndrng_Prvdr_CCN AS VARCHAR(10)))), 6),
    Rndrng_Prvdr_Org_Name,
    Rndrng_Prvdr_St,
    Rndrng_Prvdr_City,
    RIGHT('00000' + LTRIM(RTRIM(CAST(Rndrng_Prvdr_Zip5 AS VARCHAR(10)))), 5),
    Rndrng_Prvdr_State_Abrvtn,
    RIGHT('00' + LTRIM(RTRIM(CAST(Rndrng_Prvdr_State_FIPS AS VARCHAR(5)))), 2),
    CASE WHEN TRY_CAST(Rndrng_Prvdr_RUCA AS TINYINT) BETWEEN 1 AND 10
         THEN TRY_CAST(Rndrng_Prvdr_RUCA AS TINYINT) END,   -- 99 / invalid -> NULL
    Rndrng_Prvdr_RUCA_Desc
FROM dbo.stg_Medicare;

-- 3c) Hospital: add HRRP hospitals that are NOT in the Medicare file
--     (otherwise their readmission rows would break the foreign key)
INSERT INTO dbo.Hospital (CCN, State)
SELECT DISTINCT
    RIGHT('000000' + LTRIM(RTRIM(CAST(h.Facility_ID AS VARCHAR(10)))), 6),
    h.State
FROM dbo.stg_HRRP h
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.Hospital x
    WHERE x.CCN = RIGHT('000000' + LTRIM(RTRIM(CAST(h.Facility_ID AS VARCHAR(10)))), 6)
);

-- 3d) Readmission_Measure: clean HRRP values
--     Every source column is first converted to NVARCHAR, so this works
--     whether the import wizard stored a column as text or as float.
INSERT INTO dbo.Readmission_Measure (
    CCN, Condition_ID, Start_Date, End_Date,
    Number_of_Discharges, Number_of_Readmissions,
    Excess_Readmission_Ratio, Predicted_Readmission_Rate, Expected_Readmission_Rate,
    Footnote, Data_Status
)
SELECT
    RIGHT('000000' + LTRIM(RTRIM(CAST(h.Facility_ID AS VARCHAR(10)))), 6),
    c.Condition_ID,
    TRY_CAST(h.Start_Date AS DATE),
    TRY_CAST(h.End_Date   AS DATE),
    TRY_CAST(TRY_CAST(NULLIF(CAST(h.Number_of_Discharges AS NVARCHAR(50)), N'N/A') AS FLOAT) AS INT),
    TRY_CAST(TRY_CAST(NULLIF(NULLIF(CAST(h.Number_of_Readmissions AS NVARCHAR(50)), N'N/A'), N'Too Few to Report') AS FLOAT) AS INT),
    TRY_CAST(NULLIF(CAST(h.Excess_Readmission_Ratio   AS NVARCHAR(50)), N'N/A') AS DECIMAL(6,4)),
    TRY_CAST(NULLIF(CAST(h.Predicted_Readmission_Rate AS NVARCHAR(50)), N'N/A') AS DECIMAL(7,4)),
    TRY_CAST(NULLIF(CAST(h.Expected_Readmission_Rate  AS NVARCHAR(50)), N'N/A') AS DECIMAL(7,4)),
    NULLIF(LTRIM(RTRIM(CAST(h.Footnote AS NVARCHAR(50)))), N''),
    CASE
        WHEN TRY_CAST(NULLIF(CAST(h.Excess_Readmission_Ratio AS NVARCHAR(50)), N'N/A') AS DECIMAL(6,4)) IS NULL
            THEN 'Missing/Unavailable'
        WHEN CAST(h.Number_of_Readmissions AS NVARCHAR(50)) = N'Too Few to Report'
            THEN 'Too Few to Report'
        ELSE 'Reported'
    END
FROM dbo.stg_HRRP h
JOIN dbo.Condition c
    ON c.Measure_Code = h.Measure_Name;

-- 3e) Medicare_Profile
INSERT INTO dbo.Medicare_Profile (
    CCN, Tot_Benes, Tot_Submtd_Cvrd_Chrg, Tot_Pymt_Amt, Tot_Mdcr_Pymt_Amt,
    Tot_Dschrgs, Tot_Cvrd_Days, Tot_Days, Bene_Avg_Age,
    Bene_Age_LT_65_Cnt, Bene_Age_65_74_Cnt, Bene_Age_75_84_Cnt, Bene_Age_GT_84_Cnt,
    Bene_Feml_Cnt, Bene_Male_Cnt, Bene_Dual_Cnt, Bene_Ndual_Cnt,
    Pct_COPD, Pct_Heart_Failure, Pct_CKD, Pct_Diabetes, Pct_Ischemic_Heart,
    Pct_Stroke_TIA, Pct_Afib, Pct_Dementia, Pct_Depression, Bene_Avg_Risk_Scre
)
SELECT
    RIGHT('000000' + LTRIM(RTRIM(CAST(Rndrng_Prvdr_CCN AS VARCHAR(10)))), 6),
    TRY_CAST(Tot_Benes            AS INT),
    TRY_CAST(Tot_Submtd_Cvrd_Chrg AS DECIMAL(18,2)),
    TRY_CAST(Tot_Pymt_Amt         AS DECIMAL(18,2)),
    TRY_CAST(Tot_Mdcr_Pymt_Amt    AS DECIMAL(18,2)),
    TRY_CAST(Tot_Dschrgs          AS INT),
    TRY_CAST(Tot_Cvrd_Days        AS INT),
    TRY_CAST(Tot_Days             AS INT),
    TRY_CAST(Bene_Avg_Age         AS DECIMAL(6,2)),
    TRY_CAST(Bene_Age_LT_65_Cnt   AS INT),
    TRY_CAST(Bene_Age_65_74_Cnt   AS INT),
    TRY_CAST(Bene_Age_75_84_Cnt   AS INT),
    TRY_CAST(Bene_Age_GT_84_Cnt   AS INT),
    TRY_CAST(Bene_Feml_Cnt        AS INT),
    TRY_CAST(Bene_Male_Cnt        AS INT),
    TRY_CAST(Bene_Dual_Cnt        AS INT),
    TRY_CAST(Bene_Ndual_Cnt       AS INT),
    TRY_CAST(Bene_CC_PH_COPD_V2_Pct          AS DECIMAL(6,4)),
    TRY_CAST(Bene_CC_PH_HF_NonIHD_V2_Pct     AS DECIMAL(6,4)),
    TRY_CAST(Bene_CC_PH_CKD_V2_Pct           AS DECIMAL(6,4)),
    TRY_CAST(Bene_CC_PH_Diabetes_V2_Pct      AS DECIMAL(6,4)),
    TRY_CAST(Bene_CC_PH_IschemicHeart_V2_Pct AS DECIMAL(6,4)),
    TRY_CAST(Bene_CC_PH_Stroke_TIA_V2_Pct    AS DECIMAL(6,4)),
    TRY_CAST(Bene_CC_PH_Afib_V2_Pct          AS DECIMAL(6,4)),
    TRY_CAST(Bene_CC_BH_Alz_NonAlzdem_V2_Pct AS DECIMAL(6,4)),
    TRY_CAST(Bene_CC_BH_Depress_V1_Pct       AS DECIMAL(6,4)),
    TRY_CAST(Bene_Avg_Risk_Scre              AS DECIMAL(6,4))
FROM dbo.stg_Medicare;
GO


/* =====================================================================
   PART 4: VALIDATION CHECKS (screenshot these for the slide)
   ===================================================================== */

-- Row counts per table
SELECT 'Hospital' AS Table_Name, COUNT(*) AS Row_Count FROM dbo.Hospital
UNION ALL SELECT 'Condition',           COUNT(*) FROM dbo.Condition
UNION ALL SELECT 'Readmission_Measure', COUNT(*) FROM dbo.Readmission_Measure
UNION ALL SELECT 'Medicare_Profile',    COUNT(*) FROM dbo.Medicare_Profile;

-- Data completeness by condition
SELECT c.Condition_Name, r.Data_Status, COUNT(*) AS Rows
FROM dbo.Readmission_Measure r
JOIN dbo.Condition c ON c.Condition_ID = r.Condition_ID
GROUP BY c.Condition_Name, r.Data_Status
ORDER BY c.Condition_Name, r.Data_Status;

-- How many HRRP hospitals matched a Medicare profile
SELECT
    COUNT(DISTINCT r.CCN)                                         AS HRRP_Hospitals,
    COUNT(DISTINCT CASE WHEN m.CCN IS NOT NULL THEN r.CCN END)    AS Matched_To_Medicare,
    COUNT(DISTINCT CASE WHEN m.CCN IS NULL     THEN r.CCN END)    AS Not_Matched
FROM dbo.Readmission_Measure r
LEFT JOIN dbo.Medicare_Profile m ON m.CCN = r.CCN;
GO


/* =====================================================================
   PART 5: ANALYSIS QUERIES
   ===================================================================== */

-- Q1. JOIN: Heart Failure ERR alongside patient risk score and dual-eligible share
SELECT TOP 20
    h.CCN,
    h.Hospital_Name,
    h.State,
    r.Excess_Readmission_Ratio  AS HF_ERR,
    m.Bene_Avg_Risk_Scre        AS Risk_Score,
    CAST(m.Dual_Eligible_Pct * 100 AS DECIMAL(5,1)) AS Dual_Eligible_Pct
FROM dbo.Readmission_Measure r
JOIN dbo.Hospital         h ON h.CCN = r.CCN
JOIN dbo.Medicare_Profile m ON m.CCN = r.CCN
JOIN dbo.Condition        c ON c.Condition_ID = r.Condition_ID
WHERE c.Condition_Name = 'Heart Failure'
  AND r.Excess_Readmission_Ratio IS NOT NULL
ORDER BY r.Excess_Readmission_Ratio DESC;


-- Q2. GROUP BY: average ERR and penalty-risk share by state
SELECT
    h.State,
    COUNT(DISTINCT r.CCN)                                     AS Hospitals,
    CAST(AVG(r.Excess_Readmission_Ratio) AS DECIMAL(6,4))     AS Avg_ERR,
    CAST(100.0 * SUM(CASE WHEN r.Excess_Readmission_Ratio > 1 THEN 1 ELSE 0 END)
         / COUNT(*) AS DECIMAL(5,1))                          AS Pct_Above_Expected
FROM dbo.Readmission_Measure r
JOIN dbo.Hospital h ON h.CCN = r.CCN
WHERE r.Excess_Readmission_Ratio IS NOT NULL
GROUP BY h.State
HAVING COUNT(DISTINCT r.CCN) >= 10
ORDER BY Avg_ERR DESC;


-- Q3. WINDOW FUNCTION: rank hospitals within each state by Heart Failure ERR
--     (1 = worst performer in that state); shows top 3 per state
WITH HF_Ranked AS (
    SELECT
        h.State,
        h.Hospital_Name,
        r.Excess_Readmission_Ratio AS HF_ERR,
        RANK() OVER (PARTITION BY h.State
                     ORDER BY r.Excess_Readmission_Ratio DESC) AS State_Rank
    FROM dbo.Readmission_Measure r
    JOIN dbo.Hospital  h ON h.CCN = r.CCN
    JOIN dbo.Condition c ON c.Condition_ID = r.Condition_ID
    WHERE c.Condition_Name = 'Heart Failure'
      AND r.Excess_Readmission_Ratio IS NOT NULL
)
SELECT State, State_Rank, Hospital_Name, HF_ERR
FROM HF_Ranked
WHERE State_Rank <= 3
ORDER BY State, State_Rank;


-- Q4. CTE: repeat underperformers (ERR > 1 in 3 or more conditions)
WITH Hospital_Summary AS (
    SELECT
        r.CCN,
        COUNT(*)                                                  AS Conditions_Reported,
        SUM(CASE WHEN r.Excess_Readmission_Ratio > 1 THEN 1 ELSE 0 END) AS Conditions_Above_Expected,
        AVG(r.Excess_Readmission_Ratio)                           AS Avg_ERR
    FROM dbo.Readmission_Measure r
    WHERE r.Excess_Readmission_Ratio IS NOT NULL
    GROUP BY r.CCN
)
SELECT
    h.Hospital_Name,
    h.State,
    h.Rural_Urban_Group,
    s.Conditions_Reported,
    s.Conditions_Above_Expected,
    CAST(s.Avg_ERR AS DECIMAL(6,4))      AS Avg_ERR,
    m.Bene_Avg_Risk_Scre                 AS Risk_Score
FROM Hospital_Summary s
JOIN dbo.Hospital              h ON h.CCN = s.CCN
LEFT JOIN dbo.Medicare_Profile m ON m.CCN = s.CCN
WHERE s.Conditions_Above_Expected >= 3
ORDER BY s.Conditions_Above_Expected DESC, s.Avg_ERR DESC;

-- Q4b. Summary number for the slide: how many repeat underperformers?
WITH Hospital_Summary AS (
    SELECT CCN,
           SUM(CASE WHEN Excess_Readmission_Ratio > 1 THEN 1 ELSE 0 END) AS Above
    FROM dbo.Readmission_Measure
    WHERE Excess_Readmission_Ratio IS NOT NULL
    GROUP BY CCN
)
SELECT
    COUNT(*)                                        AS Total_Hospitals,
    SUM(CASE WHEN Above >= 3 THEN 1 ELSE 0 END)     AS Repeat_Underperformers,
    CAST(100.0 * SUM(CASE WHEN Above >= 3 THEN 1 ELSE 0 END) / COUNT(*) AS DECIMAL(5,1)) AS Pct
FROM Hospital_Summary;
GO


/* =====================================================================
   PART 6 (OPTIONAL): VIEW FOR POWER BI
   Connect Power BI to SQL Server and load this view instead of CSVs.
   ===================================================================== */
CREATE OR ALTER VIEW dbo.vw_Readmission_Analysis AS
SELECT
    r.CCN,
    h.Hospital_Name,
    h.State,
    h.City,
    h.Rural_Urban_Group,
    c.Condition_Name,
    c.Condition_Type,
    r.Number_of_Discharges,
    r.Number_of_Readmissions,
    r.Excess_Readmission_Ratio,
    r.Predicted_Readmission_Rate,
    r.Expected_Readmission_Rate,
    r.Data_Status,
    CASE WHEN r.Excess_Readmission_Ratio > 1 THEN 1 ELSE 0 END AS Above_Expected_Flag,
    m.Bene_Avg_Risk_Scre,
    m.Dual_Eligible_Pct,
    m.Pymt_Per_Discharge,
    m.Avg_Length_of_Stay,
    m.Tot_Mdcr_Pymt_Amt
FROM dbo.Readmission_Measure r
JOIN dbo.Hospital              h ON h.CCN = r.CCN
JOIN dbo.Condition             c ON c.Condition_ID = r.Condition_ID
LEFT JOIN dbo.Medicare_Profile m ON m.CCN = r.CCN;
GO
