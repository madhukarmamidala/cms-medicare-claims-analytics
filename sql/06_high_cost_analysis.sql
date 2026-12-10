-- 06_high_cost_analysis.sql
-- Purpose: annual high-cost concentration using the approved member_year.total_cost.
-- High-cost cohorts are ranked separately within each year.
-- This is descriptive stratification, not a predictive model.

WITH ranked AS (
  SELECT
    year,
    member_id,
    total_cost,
    chronic_count,
    ROW_NUMBER() OVER (
      PARTITION BY year
      ORDER BY total_cost DESC, member_id
    ) AS cost_rank,
    COUNT(*) OVER (PARTITION BY year) AS year_members
  FROM ban586.default.member_year
),
flagged AS (
  SELECT *,
    CASE WHEN cost_rank <= CEIL(year_members * 0.10) THEN 1 ELSE 0 END AS top10,
    CASE WHEN cost_rank <= CEIL(year_members * 0.05) THEN 1 ELSE 0 END AS top5
  FROM ranked
)
SELECT
  year,
  COUNT(*) AS total_members,
  SUM(top10) AS top10_members,
  ROUND(SUM(total_cost) / 1e6, 2) AS total_cost_m,
  ROUND(SUM(CASE WHEN top10 = 1 THEN total_cost END) / 1e6, 2) AS top10_cost_m,
  ROUND(100 * SUM(CASE WHEN top10 = 1 THEN total_cost END) / SUM(total_cost), 2) AS top10_share_pct,
  ROUND(100 * SUM(CASE WHEN top5 = 1 THEN total_cost END) / SUM(total_cost), 2) AS top5_share_pct,
  ROUND(AVG(CASE WHEN top10 = 1 THEN chronic_count END), 2) AS avg_cc_top10,
  ROUND(AVG(CASE WHEN top10 = 0 THEN chronic_count END), 2) AS avg_cc_others
FROM flagged
GROUP BY year
ORDER BY year;

-- Optional member-level review list. Keep this output private; do not publish IDs.
WITH ranked AS (
  SELECT *, ROW_NUMBER() OVER (
    PARTITION BY year ORDER BY total_cost DESC, member_id
  ) AS cost_rank
  FROM ban586.default.member_year
)
SELECT year, member_id, total_cost, chronic_count, medical_paid, rx_total_cost
FROM ranked
WHERE cost_rank <= 20
ORDER BY year, cost_rank;
