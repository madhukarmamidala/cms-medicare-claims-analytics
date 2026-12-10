-- 05_validation.sql
-- Purpose: check grain, reconciliation, and readmission output after building tables.

-- V1: one row per member-year, with no beneficiary rows lost or gained.
SELECT
  (SELECT COUNT(*) FROM member_year) AS n_rows,
  (SELECT COUNT(DISTINCT member_id, year) FROM member_year) AS n_member_year_keys,
  (SELECT COUNT(*) FROM beneficiary_2008) +
  (SELECT COUNT(*) FROM beneficiary_2009) AS n_source_beneficiary_rows;

-- V2: inpatient segment collapse and payment reconciliation.
SELECT
  (SELECT COUNT(*) FROM inpatient_stays) AS n_stays,
  (SELECT COUNT(*) FROM (
     SELECT DESYNPUF_ID, CLM_ID
     FROM inpatient
     GROUP BY DESYNPUF_ID, CLM_ID
   ) q) AS n_distinct_member_claims,
  (SELECT ROUND(SUM(paid_amt), 2) FROM inpatient_stays) AS stay_paid_total,
  (SELECT ROUND(SUM(CAST(CLM_PMT_AMT AS DOUBLE)), 2) FROM inpatient) AS raw_paid_total;

-- V3: prescription summary should retain fills and costs.
SELECT
  (SELECT SUM(rx_fills) FROM member_rx_summary) AS summary_fills,
  (SELECT COUNT(*) FROM pde) AS raw_fills,
  (SELECT ROUND(SUM(rx_total_cost), 2) FROM member_rx_summary) AS summary_rx_cost,
  (SELECT ROUND(SUM(CAST(TOT_RX_CST_AMT AS DOUBLE)), 2) FROM pde) AS raw_rx_cost;

-- V4: compare claims-based payments to beneficiary annual reimbursements.
-- These sources may legitimately differ; investigate and document the gap.
SELECT year,
       ROUND(SUM(ip_claims_paid), 2) AS inpatient_claims_paid,
       ROUND(SUM(ip_medicare_paid), 2) AS beneficiary_ip_paid,
       ROUND(SUM(op_claims_paid), 2) AS outpatient_claims_paid,
       ROUND(SUM(op_medicare_paid), 2) AS beneficiary_op_paid
FROM member_year
GROUP BY year
ORDER BY year;

-- V5: summary statistics by year.
SELECT year,
       COUNT(*) AS members,
       SUM(has_part_d) AS members_with_part_d,
       ROUND(AVG(chronic_count), 2) AS avg_chronic_count,
       ROUND(AVG(total_cost), 2) AS avg_total_cost,
       ROUND(PERCENTILE_APPROX(total_cost, 0.50), 2) AS p50_total_cost,
       ROUND(PERCENTILE_APPROX(total_cost, 0.90), 2) AS p90_total_cost,
       ROUND(PERCENTILE_APPROX(total_cost, 0.95), 2) AS p95_total_cost,
       ROUND(PERCENTILE_APPROX(total_cost, 0.99), 2) AS p99_total_cost
FROM member_year
GROUP BY year
ORDER BY year;

-- V6: descriptive readmission summary.
SELECT stay_year,
       COUNT(*) AS stays,
       SUM(is_readmission) AS stays_following_prior_admission,
       SUM(readmit_30d) AS stays_followed_by_30d_readmission,
       SUM(transfer_or_overlap_flag) AS transfer_or_overlap_flags
FROM inpatient_stays
GROUP BY stay_year
ORDER BY stay_year;
