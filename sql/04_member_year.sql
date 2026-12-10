-- 04_member_year.sql
-- Purpose: one row per beneficiary + year, combining annual beneficiary measures
-- with separately aggregated inpatient, outpatient, and prescription measures.
-- Run after 02_inpatient_stays.sql and 03_member_rx_summary.sql.

CREATE OR REPLACE TABLE member_year AS
WITH bene AS (
  SELECT 2008 AS year, * FROM beneficiary_2008
  UNION ALL
  SELECT 2009 AS year, * FROM beneficiary_2009
),
ip AS (
  SELECT member_id, stay_year AS year,
         COUNT(*) AS ip_stays,
         SUM(los_days) AS ip_days,
         SUM(is_readmission) AS ip_readmissions,
         SUM(paid_amt) AS ip_claims_paid
  FROM inpatient_stays
  GROUP BY member_id, stay_year
),
op_claim AS (
  SELECT DESYNPUF_ID AS member_id,
         CLM_ID,
         YEAR(MAX(TO_DATE(CAST(CLM_THRU_DT AS STRING), 'yyyyMMdd'))) AS year,
         SUM(CAST(CLM_PMT_AMT AS DOUBLE)) AS paid_amt
  FROM outpatient
  GROUP BY DESYNPUF_ID, CLM_ID
),
op AS (
  SELECT member_id, year,
         COUNT(*) AS op_visits,
         SUM(paid_amt) AS op_claims_paid
  FROM op_claim
  GROUP BY member_id, year
),
base AS (
  SELECT
    b.DESYNPUF_ID AS member_id,
    b.year,
    b.year - YEAR(TO_DATE(CAST(b.BENE_BIRTH_DT AS STRING), 'yyyyMMdd')) AS age,
    CASE CAST(b.BENE_SEX_IDENT_CD AS STRING)
      WHEN '1' THEN 'Male' WHEN '2' THEN 'Female' ELSE 'Unknown' END AS sex,
    CASE WHEN b.BENE_ESRD_IND = 'Y' THEN 1 ELSE 0 END AS esrd_flag,
    CAST(b.BENE_HI_CVRAGE_TOT_MONS AS INT) AS part_a_months,
    CAST(b.BENE_SMI_CVRAGE_TOT_MONS AS INT) AS part_b_months,
    CAST(b.BENE_HMO_CVRAGE_TOT_MONS AS INT) AS hmo_months,
    CAST(b.PLAN_CVRG_MOS_NUM AS INT) AS part_d_months,
    TO_DATE(CAST(b.BENE_DEATH_DT AS STRING), 'yyyyMMdd') AS death_date,
    CASE WHEN b.BENE_DEATH_DT IS NOT NULL THEN 1 ELSE 0 END AS has_recorded_death,
    CASE WHEN b.SP_ALZHDMTA = '1' THEN 1 ELSE 0 END AS cc_alzheimers,
    CASE WHEN b.SP_CHF = '1' THEN 1 ELSE 0 END AS cc_chf,
    CASE WHEN b.SP_CHRNKIDN = '1' THEN 1 ELSE 0 END AS cc_ckd,
    CASE WHEN b.SP_CNCR = '1' THEN 1 ELSE 0 END AS cc_cancer,
    CASE WHEN b.SP_COPD = '1' THEN 1 ELSE 0 END AS cc_copd,
    CASE WHEN b.SP_DEPRESSN = '1' THEN 1 ELSE 0 END AS cc_depression,
    CASE WHEN b.SP_DIABETES = '1' THEN 1 ELSE 0 END AS cc_diabetes,
    CASE WHEN b.SP_ISCHMCHT = '1' THEN 1 ELSE 0 END AS cc_ischemic_heart,
    CASE WHEN b.SP_OSTEOPRS = '1' THEN 1 ELSE 0 END AS cc_osteoporosis,
    CASE WHEN b.SP_RA_OA = '1' THEN 1 ELSE 0 END AS cc_ra_oa,
    CASE WHEN b.SP_STRKETIA = '1' THEN 1 ELSE 0 END AS cc_stroke,
    CAST(b.MEDREIMB_IP AS DOUBLE) AS ip_medicare_paid,
    CAST(b.MEDREIMB_OP AS DOUBLE) AS op_medicare_paid,
    CAST(b.MEDREIMB_CAR AS DOUBLE) AS carrier_medicare_paid,
    CAST(b.BENRES_IP AS DOUBLE) + CAST(b.BENRES_OP AS DOUBLE)
      + CAST(b.BENRES_CAR AS DOUBLE) AS member_oop_medical
  FROM bene b
)
SELECT
  base.*,
  CASE WHEN age < 65 THEN 'Under 65'
       WHEN age < 75 THEN '65-74'
       WHEN age < 85 THEN '75-84'
       ELSE '85+' END AS age_band,
  CASE WHEN part_d_months > 0 THEN 1 ELSE 0 END AS has_part_d,
  cc_alzheimers + cc_chf + cc_ckd + cc_cancer + cc_copd + cc_depression
    + cc_diabetes + cc_ischemic_heart + cc_osteoporosis + cc_ra_oa + cc_stroke
    AS chronic_count,
  COALESCE(ip.ip_stays, 0) AS ip_stays,
  COALESCE(ip.ip_days, 0) AS ip_days,
  COALESCE(ip.ip_readmissions, 0) AS ip_readmissions,
  COALESCE(ip.ip_claims_paid, 0) AS ip_claims_paid,
  COALESCE(op.op_visits, 0) AS op_visits,
  COALESCE(op.op_claims_paid, 0) AS op_claims_paid,
  COALESCE(rx.rx_fills, 0) AS rx_fills,
  COALESCE(rx.rx_distinct_drugs, 0) AS rx_distinct_drugs,
  COALESCE(rx.rx_total_cost, 0) AS rx_total_cost,
  COALESCE(rx.rx_plan_paid, 0) AS rx_plan_paid,
  ip_medicare_paid + op_medicare_paid + carrier_medicare_paid AS medical_paid,
  ip_medicare_paid + op_medicare_paid + carrier_medicare_paid
    + COALESCE(rx.rx_total_cost, 0) AS total_cost
FROM base
LEFT JOIN ip ON base.member_id = ip.member_id AND base.year = ip.year
LEFT JOIN op ON base.member_id = op.member_id AND base.year = op.year
LEFT JOIN member_rx_summary rx
  ON base.member_id = rx.member_id AND base.year = rx.year;
