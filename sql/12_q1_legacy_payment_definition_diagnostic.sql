-- Q1: LEGACY diagnostic only — do NOT use for the final dashboard KPI.
-- Reproduces the former 2008 beneficiary payment definition from the nine
-- IP/OP/carrier payment fields. It is retained to document why the earlier
-- dashboard result (63.87%) differed from the final member_year.total_cost result (56.03%).
-- Final dashboard source: ban586.default.member_year.total_cost.

WITH base AS (
    SELECT
        DESYNPUF_ID,
        MEDREIMB_IP + BENRES_IP + PPPYMT_IP
        + MEDREIMB_OP + BENRES_OP + PPPYMT_OP
        + MEDREIMB_CAR + BENRES_CAR + PPPYMT_CAR
            AS total_annual_payments
    FROM ban586.default.`2008_beneficiary_fixed`
),
ranked AS (
    SELECT
        *,
        ROW_NUMBER() OVER (
            ORDER BY total_annual_payments DESC, DESYNPUF_ID
        ) AS payment_rank,
        COUNT(*) OVER () AS total_members
    FROM base
),
summary AS (
    SELECT
        COUNT(*) AS total_members,
        SUM(total_annual_payments) AS total_payments,
        SUM(CASE WHEN payment_rank <= CEIL(total_members * 0.05)
                 THEN 1 ELSE 0 END) AS top_5_members,
        SUM(CASE WHEN payment_rank <= CEIL(total_members * 0.05)
                 THEN total_annual_payments ELSE 0 END) AS top_5_payments,
        SUM(CASE WHEN payment_rank <= CEIL(total_members * 0.10)
                 THEN 1 ELSE 0 END) AS top_10_members,
        SUM(CASE WHEN payment_rank <= CEIL(total_members * 0.10)
                 THEN total_annual_payments ELSE 0 END) AS top_10_payments
    FROM ranked
)
SELECT
    'Top 5%' AS cost_group,
    top_5_members AS members,
    ROUND(top_5_payments, 2) AS payments,
    ROUND(100.0 * top_5_payments / total_payments, 2)
        AS spending_share_pct
FROM summary
UNION ALL
SELECT
    'Top 10% (inclusive)',
    top_10_members,
    ROUND(top_10_payments, 2),
    ROUND(100.0 * top_10_payments / total_payments, 2)
FROM summary;
