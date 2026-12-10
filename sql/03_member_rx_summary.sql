-- 03_member_rx_summary.sql
-- Purpose: aggregate prescription events to one row per member + service year.
-- Keep product/service identifiers as strings so leading zeros are preserved.

CREATE OR REPLACE TABLE member_rx_summary AS
WITH fills AS (
  SELECT
    DESYNPUF_ID AS member_id,
    YEAR(TO_DATE(CAST(SRVC_DT AS STRING), 'yyyyMMdd')) AS year,
    CASE
      WHEN CAST(PROD_SRVC_ID AS STRING) RLIKE '^[0-9]+$'
      THEN LPAD(CAST(PROD_SRVC_ID AS STRING), 11, '0')
      ELSE CAST(PROD_SRVC_ID AS STRING)
    END AS ndc,
    CAST(DAYS_SUPLY_NUM AS INT) AS days_supply,
    CAST(TOT_RX_CST_AMT AS DOUBLE) AS rx_cost,
    CAST(PTNT_PAY_AMT AS DOUBLE) AS patient_pay
  FROM pde
)
SELECT
  member_id,
  year,
  COUNT(*) AS rx_fills,
  COUNT(DISTINCT ndc) AS rx_distinct_drugs,
  SUM(days_supply) AS rx_days_supply,
  SUM(rx_cost) AS rx_total_cost,
  SUM(patient_pay) AS rx_patient_pay,
  SUM(GREATEST(rx_cost - patient_pay, 0)) AS rx_plan_paid,
  MAX(rx_cost) AS rx_max_fill_cost,
  MAX_BY(ndc, rx_cost) AS rx_top_cost_ndc,
  SUM(CASE WHEN patient_pay > rx_cost THEN 1 ELSE 0 END) AS dq_patient_pay_gt_cost
FROM fills
GROUP BY member_id, year;
