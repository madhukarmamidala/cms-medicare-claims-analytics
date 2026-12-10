-- 07_chronic_condition_analysis.sql
-- Purpose: compare member costs by chronic-condition burden.
-- Association is descriptive and does not establish causality.

SELECT year,
       chronic_count,
       COUNT(*) AS members,
       ROUND(AVG(total_cost), 2) AS avg_total_cost,
       ROUND(PERCENTILE_APPROX(total_cost, 0.50), 2) AS median_total_cost,
       ROUND(PERCENTILE_APPROX(total_cost, 0.90), 2) AS p90_total_cost,
       ROUND(AVG(ip_stays), 2) AS avg_inpatient_stays,
       ROUND(AVG(rx_total_cost), 2) AS avg_rx_cost
FROM member_year
GROUP BY year, chronic_count
ORDER BY year, chronic_count;

-- Condition-level comparison across all 11 chronic-condition flags.
-- A member with several conditions appears once per condition.
WITH condition_flags AS (
  SELECT year, member_id, total_cost, ip_stays, rx_total_cost,
         condition_name, has_condition
  FROM member_year
  LATERAL VIEW STACK(
    11,
    'Alzheimers', cc_alzheimers,
    'CHF', cc_chf,
    'Chronic Kidney Disease', cc_ckd,
    'Cancer', cc_cancer,
    'COPD', cc_copd,
    'Depression', cc_depression,
    'Diabetes', cc_diabetes,
    'Ischemic Heart Disease', cc_ischemic_heart,
    'Osteoporosis', cc_osteoporosis,
    'Rheumatoid Arthritis / Osteoarthritis', cc_ra_oa,
    'Stroke / TIA', cc_stroke
  ) s AS condition_name, has_condition
)
SELECT year, condition_name, COUNT(*) AS members,
       ROUND(AVG(total_cost), 2) AS avg_total_cost,
       ROUND(PERCENTILE_APPROX(total_cost, 0.50), 2) AS median_total_cost,
       ROUND(AVG(ip_stays), 2) AS avg_inpatient_stays,
       ROUND(AVG(rx_total_cost), 2) AS avg_rx_cost
FROM condition_flags
WHERE has_condition = 1
GROUP BY year, condition_name
ORDER BY year, avg_total_cost DESC;
