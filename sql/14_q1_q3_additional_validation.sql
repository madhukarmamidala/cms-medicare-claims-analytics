-- 14_q1_q3_additional_validation.sql
-- Cross-checks for the modelling dataset, the 2009 top decile, the 5+ condition
-- cohort, and the condition-pair profile. Run after 04a and 04b.
-- Run each SELECT separately in Databricks SQL.

-- A. Confirm train/test population and high-cost outcome prevalence.
-- Expected counts:
-- TEST: 22,908 members; 2,291 high-cost members; 10% prevalence.
-- TRAIN: 91,630 members; 9,163 high-cost members; 10% prevalence.
DESCRIBE TABLE ban586.default.high_cost_model_dataset;

SELECT
    data_split,
    COUNT(*) AS members,
    SUM(CASE WHEN high_cost_top_10_2009 = 1 THEN 1 ELSE 0 END)
        AS high_cost_members,
    ROUND(100.0 * AVG(high_cost_top_10_2009), 2)
        AS high_cost_prevalence_pct
FROM ban586.default.high_cost_model_dataset
GROUP BY data_split
ORDER BY data_split;

-- B. 2009 top-decile average cost using member_year.total_cost.
WITH ranked AS (
    SELECT
        member_id,
        total_cost,
        ROW_NUMBER() OVER (
            ORDER BY total_cost DESC, member_id
        ) AS cost_rank,
        COUNT(*) OVER () AS total_members
    FROM ban586.default.member_year
    WHERE year = 2009
)
SELECT
    COUNT(*) AS high_cost_members,
    ROUND(SUM(total_cost), 2) AS total_high_cost_spending,
    ROUND(AVG(total_cost), 2) AS avg_high_cost_member_cost
FROM ranked
WHERE cost_rank <= CEIL(total_members * 0.10);

-- C. Validate 5+ chronic-condition cohort against inpatient stay records.
WITH cohort AS (
    SELECT member_id, chronic_count, total_cost, ip_stays
    FROM ban586.default.member_year
    WHERE year = 2008 AND chronic_count >= 5
),
stays AS (
    SELECT s.member_id, s.claim_id, s.paid_amt
    FROM ban586.default.inpatient_stays s
    INNER JOIN cohort c ON s.member_id = c.member_id
    WHERE s.stay_year = 2008
)
SELECT
    (SELECT COUNT(*) FROM cohort) AS members_5plus_conditions,
    (SELECT SUM(ip_stays) FROM cohort) AS member_year_inpatient_stays,
    COUNT(*) AS inpatient_stay_records,
    ROUND(SUM(paid_amt), 2) AS inpatient_payments,
    ROUND(AVG(paid_amt), 2) AS avg_payment_per_stay
FROM stays;

-- D. Validate the CKD + COPD pair-profile row.
-- estimated_total_group_cost is members multiplied by average cost;
-- it is an estimate, not an independently summed group-level cost.
SELECT
    year,
    condition_pair,
    members,
    ROUND(avg_total_cost, 2) AS avg_total_cost,
    ROUND(members * avg_total_cost, 2) AS estimated_total_group_cost
FROM ban586.default.chronic_condition_pair_profile
WHERE year = 2008
  AND condition_pair LIKE '%COPD%'
  AND condition_pair LIKE '%Chronic Kidney Disease%';
