-- 02_inpatient_stays.sql
-- Purpose: collapse medical claim segments to one row per member + inpatient claim,
-- then calculate the next-admission interval for readmission analysis.
-- Assumption: raw date fields are stored as yyyyMMdd strings/numbers.
-- Review the data dictionary and validation output before interpreting results.

CREATE OR REPLACE TABLE inpatient_stays AS
WITH claim AS (
  SELECT
    DESYNPUF_ID AS member_id,
    CLM_ID AS claim_id,
    MIN(TO_DATE(CAST(CLM_ADMSN_DT AS STRING), 'yyyyMMdd')) AS admit_date,
    MAX(TO_DATE(CAST(NCH_BENE_DSCHRG_DT AS STRING), 'yyyyMMdd')) AS discharge_date,
    SUM(CAST(CLM_PMT_AMT AS DOUBLE)) AS paid_amt,
    MAX(CASE WHEN CAST(SEGMENT AS STRING) = '1' THEN PRVDR_NUM END) AS provider_id,
    MAX(CASE WHEN CAST(SEGMENT AS STRING) = '1' THEN CLM_DRG_CD END) AS drg_code,
    MAX(CASE WHEN CAST(SEGMENT AS STRING) = '1' THEN ADMTNG_ICD9_DGNS_CD END) AS admit_dx,
    MAX(CASE WHEN CAST(SEGMENT AS STRING) = '1' THEN ICD9_DGNS_CD_1 END) AS primary_dx,
    COUNT(*) AS n_segments
  FROM inpatient
  GROUP BY DESYNPUF_ID, CLM_ID
),
seq AS (
  SELECT c.*,
         ROW_NUMBER() OVER (
           PARTITION BY member_id
           ORDER BY admit_date, discharge_date, claim_id
         ) AS stay_seq,
         LAG(discharge_date) OVER (
           PARTITION BY member_id
           ORDER BY admit_date, discharge_date, claim_id
         ) AS prev_discharge_date,
         LEAD(admit_date) OVER (
           PARTITION BY member_id
           ORDER BY admit_date, discharge_date, claim_id
         ) AS next_admit_date
  FROM claim c
)
SELECT *,
       YEAR(discharge_date) AS stay_year,
       DATEDIFF(discharge_date, admit_date) AS los_days,
       DATEDIFF(next_admit_date, discharge_date) AS days_to_next_admit,
       CASE WHEN DATEDIFF(admit_date, prev_discharge_date) BETWEEN 1 AND 30
            THEN 1 ELSE 0 END AS is_readmission,
       CASE WHEN DATEDIFF(next_admit_date, discharge_date) BETWEEN 1 AND 30
            THEN 1 ELSE 0 END AS readmit_30d,
       CASE WHEN DATEDIFF(next_admit_date, discharge_date) <= 0
            THEN 1 ELSE 0 END AS transfer_or_overlap_flag
FROM seq;
