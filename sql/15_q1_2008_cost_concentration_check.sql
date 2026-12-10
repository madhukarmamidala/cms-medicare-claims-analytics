-- Q1: 2008 spending concentration check.
-- Approved cost definition: member_year.total_cost.
WITH ranked AS (
    SELECT
        member_id,
        total_cost,
        ROW_NUMBER() OVER (ORDER BY total_cost DESC, member_id) AS cost_rank,
        COUNT(*) OVER () AS total_members
    FROM ban586.default.member_year
    WHERE year = 2008
)
SELECT
    MAX(total_members) AS total_members,
    ROUND(SUM(total_cost), 2) AS total_member_spending,
    SUM(CASE WHEN cost_rank <= CEIL(total_members * 0.05)
             THEN 1 ELSE 0 END) AS top_5_members,
    ROUND(SUM(CASE WHEN cost_rank <= CEIL(total_members * 0.05)
                   THEN total_cost ELSE 0 END), 2) AS top_5_spending,
    ROUND(100.0 * SUM(CASE WHEN cost_rank <= CEIL(total_members * 0.05)
                           THEN total_cost ELSE 0 END) / SUM(total_cost), 2)
        AS top_5_spending_share_pct,
    SUM(CASE WHEN cost_rank <= CEIL(total_members * 0.10)
             THEN 1 ELSE 0 END) AS top_10_members,
    ROUND(SUM(CASE WHEN cost_rank <= CEIL(total_members * 0.10)
                   THEN total_cost ELSE 0 END), 2) AS top_10_spending,
    ROUND(100.0 * SUM(CASE WHEN cost_rank <= CEIL(total_members * 0.10)
                           THEN total_cost ELSE 0 END) / SUM(total_cost), 2)
        AS top_10_spending_share_pct
FROM ranked;
