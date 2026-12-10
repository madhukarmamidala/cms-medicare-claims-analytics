-- 08_prescription_analysis.sql
-- Purpose: identify product/service identifiers and members associated with Rx spending.

-- A. Top product/service identifiers by service year and total prescription cost.
-- Aggregate the source fills by NDC; do not assign a member's entire cost to their most expensive drug.
WITH fills AS (
  SELECT
    YEAR(TO_DATE(CAST(SRVC_DT AS STRING), 'yyyyMMdd')) AS year,
    CASE
      WHEN CAST(PROD_SRVC_ID AS STRING) RLIKE '^[0-9]+$'
      THEN LPAD(CAST(PROD_SRVC_ID AS STRING), 11, '0')
      ELSE CAST(PROD_SRVC_ID AS STRING)
    END AS ndc,
    CAST(TOT_RX_CST_AMT AS DOUBLE) AS rx_cost
  FROM pde
)
-- Ranked within each year so both 2008 and 2009 appear. A global
-- ORDER BY year ... LIMIT 100 would return only the first year's rows.
, ndc_year AS (
  SELECT year, ndc,
         COUNT(*) AS prescription_fills,
         SUM(rx_cost) AS total_rx_cost
  FROM fills
  WHERE ndc IS NOT NULL AND year IN (2008, 2009)
  GROUP BY year, ndc
),
ranked AS (
  SELECT *,
         ROW_NUMBER() OVER (PARTITION BY year ORDER BY total_rx_cost DESC, ndc) AS cost_rank
  FROM ndc_year
)
SELECT year, cost_rank, ndc, prescription_fills, ROUND(total_rx_cost, 2) AS total_rx_cost
FROM ranked
WHERE cost_rank <= 50
ORDER BY year, cost_rank;

-- B. Members with the highest prescription cost.
-- Ranked within each year. Member IDs are synthetic, but keep this output out of
-- public dashboards anyway.
WITH ranked AS (
  SELECT *,
         ROW_NUMBER() OVER (PARTITION BY year ORDER BY rx_total_cost DESC, member_id) AS cost_rank
  FROM member_rx_summary
  WHERE year IN (2008, 2009)
)
SELECT year, cost_rank, member_id, rx_fills, rx_distinct_drugs,
       rx_total_cost, rx_plan_paid, rx_max_fill_cost, rx_top_cost_ndc,
       dq_patient_pay_gt_cost
FROM ranked
WHERE cost_rank <= 50
ORDER BY year, cost_rank;

-- Note: PROD_SRVC_ID/NDC is an identifier, not a drug name.
-- Use an authoritative product lookup before presenting drug names.
