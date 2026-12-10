-- 04b_build_chronic_condition_pair_profile.sql
-- Purpose: build the condition-pair cost profile used in Q3 and in
-- 14_q1_q3_additional_validation.sql (query D).
-- Grain: one row per year + pair of chronic conditions (55 pairs per year).
-- A member with k conditions contributes to k*(k-1)/2 pairs, so pair rows overlap
-- and must not be summed. Associations only; not causal.
-- Run after 04_member_year.sql.
-- Medians use PERCENTILE_APPROX, which can shift by one $10 step between engines
-- or cluster layouts. All other columns are exact.

CREATE OR REPLACE TABLE chronic_condition_pair_profile AS
WITH flags AS (
  SELECT year, member_id, total_cost, medical_paid, rx_total_cost, chronic_count,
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
  WHERE year IN (2008, 2009)
),
present AS (
  SELECT * FROM flags WHERE has_condition = 1
),
pairs AS (
  SELECT a.year, a.member_id, a.total_cost, a.medical_paid, a.rx_total_cost,
         a.chronic_count,
         CONCAT(a.condition_name, ' + ', b.condition_name) AS condition_pair
  FROM present a
  INNER JOIN present b
    ON a.year = b.year
   AND a.member_id = b.member_id
   AND a.condition_name < b.condition_name
),
year_baseline AS (
  SELECT year, COUNT(*) AS year_members, AVG(total_cost) AS annual_avg_cost
  FROM member_year
  WHERE year IN (2008, 2009)
  GROUP BY year
),
pair_stats AS (
  SELECT year, condition_pair,
         COUNT(*) AS members,
         AVG(total_cost) AS avg_total_cost,
         PERCENTILE_APPROX(total_cost, 0.5) AS median_total_cost,
         AVG(medical_paid) AS avg_medical_paid,
         AVG(rx_total_cost) AS avg_rx_cost,
         AVG(chronic_count) AS avg_chronic_count
  FROM pairs
  GROUP BY year, condition_pair
)
SELECT p.year,
       ROW_NUMBER() OVER (PARTITION BY p.year ORDER BY p.avg_total_cost DESC, p.condition_pair)
         AS cost_rank,
       p.condition_pair,
       p.members,
       ROUND(100.0 * p.members / y.year_members, 2) AS member_prevalence_pct,
       ROUND(p.avg_total_cost, 2) AS avg_total_cost,
       ROUND(p.median_total_cost, 2) AS median_total_cost,
       ROUND(p.avg_medical_paid, 2) AS avg_medical_paid,
       ROUND(p.avg_rx_cost, 2) AS avg_rx_cost,
       ROUND(p.avg_chronic_count, 2) AS avg_chronic_count,
       ROUND(y.annual_avg_cost, 2) AS annual_avg_cost,
       ROUND(ROUND(p.avg_total_cost, 2) - ROUND(y.annual_avg_cost, 2), 2) AS avg_cost_above_annual_baseline,
       ROUND(100.0 * (p.avg_total_cost - y.annual_avg_cost) / y.annual_avg_cost, 2)
         AS avg_cost_above_baseline_pct
FROM pair_stats p
INNER JOIN year_baseline y ON p.year = y.year;

SELECT year, cost_rank, condition_pair, members, avg_total_cost, avg_cost_above_baseline_pct
FROM chronic_condition_pair_profile
WHERE cost_rank <= 10
ORDER BY year, cost_rank;
