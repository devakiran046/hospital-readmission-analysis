# Predicting Hospital Readmissions & Financial Risk

**An End-to-End Healthcare Analytics Capstone**
Connecting CMS clinical outcomes with hospital inpatient financials to protect patient health and revenue.

MS Business Analytics Capstone · Lewis University · Fall 2026
Team: Kareem Unnisa Begum, Arifullah Baktiari Syed, Deva

---

## The Problem

Under Medicare's **Hospital Readmissions Reduction Program (HRRP)**, hospitals with more 30-day readmissions than expected lose **up to 3% of their Medicare inpatient payments**. For fiscal year 2027, about **80% of U.S. hospitals (2,334)** are being penalized.

Hospitals only see these results after the measurement period ends, when the penalty is already locked in. This project uses public CMS data to identify high-risk hospitals and conditions early and to estimate the financial value of reducing readmissions.

---

## Data Sources

| Dataset | Source | Grain | Key Content |
|---|---|---|---|
| Hospital Readmissions Reduction Program (HRRP) | [CMS Provider Data](https://data.cms.gov/provider-data/dataset/9n3s-kdb3) | One row per hospital per condition | Excess Readmission Ratio (ERR), predicted and expected readmission rates, discharges, readmissions (Jul 2021 – Jun 2024) |
| Medicare Inpatient Hospitals by Provider | [CMS Data](https://data.cms.gov/provider-summary-by-type-of-service/medicare-inpatient-hospitals/medicare-inpatient-hospitals-by-provider) | One row per hospital | Payments, discharges, patient age, chronic conditions, dual-eligibility, average risk score, rural/urban (RUCA) code |

The datasets are joined on the hospital's **CMS Certification Number (CCN)**.

**Six conditions measured:** Heart Attack (AMI), Heart Failure (HF), Pneumonia (PN), COPD, Bypass Surgery (CABG), Hip/Knee Replacement.

**Key metric: Excess Readmission Ratio (ERR)**

```
ERR = Predicted Readmission Rate / Expected Readmission Rate
```

- ERR > 1.0 → more readmissions than expected for the hospital's patient mix (penalty risk)
- ERR < 1.0 → better than expected

---

## Project Workflow

```
CMS CSV files
   → Data cleaning & quality checks
   → SQL Server relational database
   → Power BI data model & visualizations
   → Machine learning models
   → Financial forecasting & ROI simulation
   → Executive dashboard & 90-day action plan
```

### 1. Data Cleaning & Quality
- Converted text placeholders ("N/A", "Too Few to Report") to nulls and fixed data types
- Padded hospital IDs to 6 characters (leading zeros were lost on import)
- Flagged each record as Reported / Too Few to Report / Missing
- Identified right-skewed payments: **mean $43.06M vs. median $21.74M** per hospital

### 2. Database Management (SQL Server)
Designed a normalized relational database with 4 tables:

| Table | Purpose |
|---|---|
| `Hospital` | Who and where: name, location, state, rural/urban group |
| `Condition` | The 6 measured conditions |
| `Readmission_Measure` | Performance per hospital and condition: ERR, predicted and expected rates |
| `Medicare_Profile` | Patient mix and finances: payments, age, chronic conditions, risk score |

- **18,330** hospital-condition records loaded
- **98%** of HRRP hospitals matched to Medicare data (3,000 of 3,055)
- Primary keys, foreign keys, and CHECK constraints enforce data quality

Business queries included:
- **Highest-risk states:** Massachusetts had the highest average ERR (1.034)
- **Worst Heart Failure performers:** 8 of the top 10 hospitals served below 32% low-income (dual-eligible) patients, pointing to internal process gaps rather than patient mix alone
- State-level hospital rankings using window functions and repeat underperformers using CTEs

### 3. Visualization (Power BI)
- Data quality by condition
- Readmission rate by condition (Heart Failure highest at about 19%)
- Share of records above expected by condition
- Rural vs. urban comparison

### 4. Predictive Modeling

| Model | Type | Result |
|---|---|---|
| Ridge Regression | Linear baseline | R² = 2.61% |
| ElasticNet | Regularized linear | R² = 4.18% |
| Decision Tree | Non-linear | R² = 12.45% (4.8× the baseline) |
| Logistic Regression | Classifier (ERR > 1) | ROC-AUC = 0.762 |

- **Top predictive features:** patient risk score, heart conditions, diabetes
- **Threshold tuning:** lowering the classification cutoff from 0.50 to 0.38 for cardiac conditions raised sensitivity to about **88%** of penalty cases, trading a few low-cost false alerts for fewer missed penalties

### 5. Financial Forecasting & ROI

Scenario-based estimate for a targeted care navigation program:

| Item | Annual Amount |
|---|---|
| Care navigator team cost | $140,000 |
| HRRP penalty avoided | $460,000 |
| **Net savings** | **$320,000** |
| **Return on investment** | **+228%** |

### 6. Dashboards
- **Executive dashboard:** KPIs, condition risk, hospital size quartiles, model results, and a CFO simulator
- **Decision support tool:** staffing sliders, ERR threshold alerts, and live break-even analysis

---

## 90-Day Action Plan

| Phase | Focus | Actions |
|---|---|---|
| Days 1–30 | Integrate | Admission scoring to flag high-risk cardiac and diabetic patients |
| Days 31–60 | Intervene | 48-hour bundles: telehealth check-ins, medication reconciliation, transit support |
| Days 61–90 | Scale | Regional hub sharing nurse navigators across smaller hospitals |

---

## Limitations

- **Privacy suppression:** 3,683 low-volume records marked "Too Few to Report" by CMS
- **Hospital-level data:** no individual patient records or clinical vitals
- **Timeframe mismatch:** 3-year readmission window vs. single-year payment data
- **Unobserved factors:** staffing levels and care processes are not in public CMS files
- Financial estimates are scenario-based approximations, not actual CMS penalty calculations

---

## Course Integration

| Course | How It Was Used |
|---|---|
| Quantitative Methods for Business | Data cleaning, descriptive statistics, skew analysis |
| Database Management | 4-table SQL Server database with constraints and business queries |
| Business Data Warehousing | ETL process and analytical data model |
| Business Intelligence & Data Analysis | KPIs and SQL-based business analysis |
| Visualizing Information | Power BI charts |
| Data Mining for Business Decisions | Regression, decision tree, classification, threshold tuning |
| Business Forecasting & Visualization | ROI scenarios and financial simulator |
| Healthcare | HRRP policy, ERR, and clinical context |

---

## Repository Structure

```
hospital-readmission-analysis/
├── README.md
├── sql/
│   └── readmission_database.sql   # Schema, cleaning, loading, and analysis queries
├── powerbi/                        # Power BI dashboard file(s)
├── models/                         # Python notebooks for ML models
└── images/                         # Dashboard and chart screenshots
```

Raw CMS data is not included. Download it from the source links above.

---

## Tools

SQL Server (SSMS) · Power BI · Python · Canva

---

## Future Work

- **Live EHR streams:** score individual patients at hospital admission
- **Social indices:** add ZIP-level transportation and food access data
- **Automated alerts:** trigger nurse tasks inside clinical workflows
