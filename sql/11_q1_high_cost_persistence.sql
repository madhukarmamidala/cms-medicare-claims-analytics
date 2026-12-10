-- Q1: High-cost member persistence from 2008 to 2009
-- Definition: top 10% of member_year.total_cost, ranked independently within each year.
-- This is a cohort-transition analysis, not a prospective prediction model.

WITH ranked_members AS (
    SELECT
        member_id,
        year,
        total_cost,
        ROW_NUMBER() OVER (
            PARTITION BY year
            ORDER BY total_cost DESC, member_id
        ) AS cost_rank,
        COUNT(*) OVER (PARTITION BY year) AS year_members
    FROM ban586.default.member_year
    WHERE year IN (2008, 2009)
),
member_flags AS (
    SELECT
        member_id,
        year,
        total_cost,
        CASE WHEN cost_rank <= CEIL(year_members * 0.10)
             THEN 1 ELSE 0 END AS top_10_flag
    FROM ranked_members
),
high_cost_2008 AS (
    SELECT member_id
    FROM member_flags
    WHERE year = 2008 AND top_10_flag = 1
),
all_members_2009 AS (
    SELECT member_id, top_10_flag
    FROM member_flags
    WHERE year = 2009
)
SELECT
    COUNT(*) AS members_in_2008_top_10,
    SUM(CASE WHEN b.member_id IS NOT NULL AND b.top_10_flag = 1
             THEN 1 ELSE 0 END) AS still_high_cost_2009,
    SUM(CASE WHEN b.member_id IS NOT NULL AND b.top_10_flag = 0
             THEN 1 ELSE 0 END) AS dropped_out_of_top_10,
    SUM(CASE WHEN b.member_id IS NULL THEN 1 ELSE 0 END)
        AS not_present_in_2009,
    ROUND(
        100.0 * SUM(CASE WHEN b.member_id IS NOT NULL AND b.top_10_flag = 1
                         THEN 1 ELSE 0 END) / COUNT(*),
        2
    ) AS persistence_rate_pct
FROM high_cost_2008 a
LEFT JOIN all_members_2009 b
    ON a.member_id = b.member_id;
