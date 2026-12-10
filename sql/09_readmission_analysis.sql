-- 09_readmission_analysis.sql
-- Purpose: summarize 30-day readmission outcomes by year and selected stay characteristics.
-- Validate index-stay eligibility and follow-up-window rules before reporting a formal rate.

-- A. Descriptive 30-day readmission count by discharge year.
SELECT stay_year,
       COUNT(*) AS inpatient_stays,
       SUM(readmit_30d) AS stays_followed_by_readmission_within_30d,
       ROUND(100.0 * SUM(readmit_30d) / NULLIF(COUNT(*), 0), 2) AS crude_readmission_pct,
       SUM(transfer_or_overlap_flag) AS transfer_or_overlap_flags
FROM inpatient_stays
GROUP BY stay_year
ORDER BY stay_year;

-- B. Readmission by primary diagnosis code.
SELECT stay_year, primary_dx,
       COUNT(*) AS stays,
       SUM(readmit_30d) AS 30d_readmissions,
       ROUND(100.0 * SUM(readmit_30d) / NULLIF(COUNT(*), 0), 2) AS crude_readmission_pct,
       ROUND(AVG(los_days), 2) AS avg_length_of_stay,
       ROUND(AVG(paid_amt), 2) AS avg_claim_paid
FROM inpatient_stays
WHERE primary_dx IS NOT NULL
GROUP BY stay_year, primary_dx
HAVING COUNT(*) >= 30
ORDER BY stay_year, crude_readmission_pct DESC;
