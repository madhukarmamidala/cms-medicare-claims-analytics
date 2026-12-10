-- 01_data_quality_profile.sql
-- Purpose: source counts, null checks, candidate key checks, and member-link integrity.

-- A. Source row counts
SELECT '2008_beneficiary_fixed' AS dataset, COUNT(*) AS row_count
FROM ban586.default.`2008_beneficiary_fixed`
UNION ALL
SELECT '2009_beneficiary', COUNT(*) FROM ban586.default.`2009_beneficiary`
UNION ALL
SELECT 'inpatient_claims', COUNT(*) FROM ban586.default.inpatient_claims
UNION ALL
SELECT 'outpatient_claims', COUNT(*) FROM ban586.default.outpatient_claims
UNION ALL
SELECT 'prescription_drug_events', COUNT(*) FROM ban586.default.prescription_drug_events;

-- B. Beneficiary key uniqueness
SELECT '2008_beneficiary_fixed' AS dataset,
       COUNT(*) AS total_rows,
       COUNT(DISTINCT DESYNPUF_ID) AS distinct_member_ids,
       COUNT(*) - COUNT(DISTINCT DESYNPUF_ID) AS rows_beyond_distinct_ids
FROM ban586.default.`2008_beneficiary_fixed`
UNION ALL
SELECT '2009_beneficiary', COUNT(*), COUNT(DISTINCT DESYNPUF_ID),
       COUNT(*) - COUNT(DISTINCT DESYNPUF_ID)
FROM ban586.default.`2009_beneficiary`;

-- C. Prescription event key uniqueness
SELECT COUNT(*) AS total_rows,
       COUNT(DISTINCT PDE_ID) AS distinct_pde_ids,
       COUNT(*) - COUNT(DISTINCT PDE_ID) AS rows_beyond_distinct_ids
FROM ban586.default.prescription_drug_events;

-- D. Missing dates and payments in medical claims
SELECT 'inpatient_claims' AS dataset,
       COUNT(*) AS total_rows,
       SUM(CASE WHEN CLM_FROM_DT IS NULL THEN 1 ELSE 0 END) AS missing_from_date,
       ROUND(100.0 * SUM(CASE WHEN CLM_FROM_DT IS NULL THEN 1 ELSE 0 END)
             / COUNT(*), 2) AS missing_from_date_pct,
       SUM(CASE WHEN CLM_THRU_DT IS NULL THEN 1 ELSE 0 END) AS missing_thru_date,
       SUM(CASE WHEN CLM_PMT_AMT IS NULL THEN 1 ELSE 0 END) AS missing_payment
FROM ban586.default.inpatient_claims
UNION ALL
SELECT 'outpatient_claims', COUNT(*),
       SUM(CASE WHEN CLM_FROM_DT IS NULL THEN 1 ELSE 0 END),
       ROUND(100.0 * SUM(CASE WHEN CLM_FROM_DT IS NULL THEN 1 ELSE 0 END)
             / COUNT(*), 2),
       SUM(CASE WHEN CLM_THRU_DT IS NULL THEN 1 ELSE 0 END),
       SUM(CASE WHEN CLM_PMT_AMT IS NULL THEN 1 ELSE 0 END)
FROM ban586.default.outpatient_claims;

-- E. Missing selected prescription fields
SELECT COUNT(*) AS total_rows,
       SUM(CASE WHEN DESYNPUF_ID IS NULL THEN 1 ELSE 0 END) AS missing_member_id,
       SUM(CASE WHEN PDE_ID IS NULL THEN 1 ELSE 0 END) AS missing_pde_id,
       SUM(CASE WHEN SRVC_DT IS NULL THEN 1 ELSE 0 END) AS missing_service_date,
       SUM(CASE WHEN PROD_SRVC_ID IS NULL THEN 1 ELSE 0 END) AS missing_product_id,
       SUM(CASE WHEN TOT_RX_CST_AMT IS NULL THEN 1 ELSE 0 END) AS missing_rx_cost
FROM ban586.default.prescription_drug_events;

-- F. Claim segments and missing start dates
SELECT 'inpatient_claims' AS dataset, CAST(SEGMENT AS STRING) AS segment,
       COUNT(*) AS rows_in_segment,
       SUM(CASE WHEN CLM_FROM_DT IS NULL THEN 1 ELSE 0 END) AS missing_from_dates
FROM ban586.default.inpatient_claims
GROUP BY SEGMENT
UNION ALL
SELECT 'outpatient_claims', CAST(SEGMENT AS STRING), COUNT(*),
       SUM(CASE WHEN CLM_FROM_DT IS NULL THEN 1 ELSE 0 END)
FROM ban586.default.outpatient_claims
GROUP BY SEGMENT
ORDER BY dataset, segment;

-- G. Candidate medical claim-segment keys.
-- Compare total_rows to distinct_candidate_keys. Equal counts support uniqueness.
SELECT 'inpatient_claims' AS dataset,
       COUNT(*) AS total_rows,
       COUNT(DISTINCT DESYNPUF_ID, CLM_ID, SEGMENT) AS distinct_candidate_keys
FROM ban586.default.inpatient_claims
UNION ALL
SELECT 'outpatient_claims', COUNT(*),
       COUNT(DISTINCT DESYNPUF_ID, CLM_ID, SEGMENT)
FROM ban586.default.outpatient_claims;

-- H. Member IDs matched to either beneficiary year.
-- This tests existence in the combined member list, not year-specific eligibility.
WITH beneficiaries AS (
  SELECT DESYNPUF_ID FROM ban586.default.`2008_beneficiary_fixed`
  UNION
  SELECT DESYNPUF_ID FROM ban586.default.`2009_beneficiary`
)
SELECT 'inpatient_claims' AS dataset, COUNT(*) AS total_rows,
       SUM(CASE WHEN b.DESYNPUF_ID IS NOT NULL THEN 1 ELSE 0 END) AS matched_rows,
       SUM(CASE WHEN b.DESYNPUF_ID IS NULL THEN 1 ELSE 0 END) AS unmatched_rows
FROM ban586.default.inpatient_claims c
LEFT JOIN beneficiaries b ON c.DESYNPUF_ID = b.DESYNPUF_ID
UNION ALL
SELECT 'outpatient_claims', COUNT(*),
       SUM(CASE WHEN b.DESYNPUF_ID IS NOT NULL THEN 1 ELSE 0 END),
       SUM(CASE WHEN b.DESYNPUF_ID IS NULL THEN 1 ELSE 0 END)
FROM ban586.default.outpatient_claims c
LEFT JOIN beneficiaries b ON c.DESYNPUF_ID = b.DESYNPUF_ID
UNION ALL
SELECT 'prescription_drug_events', COUNT(*),
       SUM(CASE WHEN b.DESYNPUF_ID IS NOT NULL THEN 1 ELSE 0 END),
       SUM(CASE WHEN b.DESYNPUF_ID IS NULL THEN 1 ELSE 0 END)
FROM ban586.default.prescription_drug_events c
LEFT JOIN beneficiaries b ON c.DESYNPUF_ID = b.DESYNPUF_ID;

-- I. Negative annual reimbursements in the beneficiary files.
-- These are payment adjustments. They are kept in member_year.total_cost
-- (excluding them changes no reported KPI at two decimals) but are documented here.
SELECT '2008' AS year,
       SUM(CASE WHEN MEDREIMB_IP < 0 THEN 1 ELSE 0 END) AS neg_ip_rows,
       MIN(MEDREIMB_IP) AS min_ip,
       SUM(CASE WHEN MEDREIMB_OP < 0 THEN 1 ELSE 0 END) AS neg_op_rows,
       MIN(MEDREIMB_OP) AS min_op,
       SUM(CASE WHEN MEDREIMB_CAR < 0 THEN 1 ELSE 0 END) AS neg_carrier_rows
FROM ban586.default.`2008_beneficiary_fixed`
UNION ALL
SELECT '2009',
       SUM(CASE WHEN MEDREIMB_IP < 0 THEN 1 ELSE 0 END), MIN(MEDREIMB_IP),
       SUM(CASE WHEN MEDREIMB_OP < 0 THEN 1 ELSE 0 END), MIN(MEDREIMB_OP),
       SUM(CASE WHEN MEDREIMB_CAR < 0 THEN 1 ELSE 0 END)
FROM ban586.default.`2009_beneficiary`;
