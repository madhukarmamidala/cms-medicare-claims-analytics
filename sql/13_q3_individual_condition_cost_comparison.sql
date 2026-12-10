-- Q3: Individual chronic-condition cost comparison
-- Compare members WITH vs WITHOUT each condition using member_year.total_cost.

WITH condition_data AS (
    SELECT
        year,
        total_cost,
        STACK(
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
        ) AS (condition_name, has_condition)
    FROM ban586.default.member_year
    WHERE year IN (2008, 2009)
),
condition_summary AS (
    SELECT
        year,
        condition_name,
        SUM(CASE WHEN has_condition = 1 THEN 1 ELSE 0 END)
            AS members_with_condition,
        SUM(CASE WHEN has_condition = 0 THEN 1 ELSE 0 END)
            AS members_without_condition,
        ROUND(AVG(CASE WHEN has_condition = 1 THEN total_cost END), 2)
            AS avg_cost_with_condition,
        ROUND(AVG(CASE WHEN has_condition = 0 THEN total_cost END), 2)
            AS avg_cost_without_condition
    FROM condition_data
    GROUP BY year, condition_name
),
comparison_data AS (
    SELECT year, condition_name,
           'With condition' AS comparison_group,
           members_with_condition AS members,
           avg_cost_with_condition AS avg_total_cost
    FROM condition_summary
    UNION ALL
    SELECT year, condition_name,
           'Without condition' AS comparison_group,
           members_without_condition AS members,
           avg_cost_without_condition AS avg_total_cost
    FROM condition_summary
)
SELECT *
FROM comparison_data
ORDER BY year, condition_name, comparison_group;
