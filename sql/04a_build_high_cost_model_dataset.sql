-- 04a_build_high_cost_model_dataset.sql
-- Purpose: build the modelling table used by python/01_high_cost_member_prediction.py.
-- Grain: one row per member present in 2009 (every 2009 member also has a 2008 record).
-- Features: 2008 values only. Target: top 10% of 2009 member_year.total_cost.
-- Run after 04_member_year.sql.
--
-- Split: deterministic, stratified 80/20. Within each target class, members are
-- ordered by a hash of member_id and the first CEIL(20%) go to TEST. This gives
-- 91,630 TRAIN / 22,908 TEST rows and 10% prevalence in each split, the same counts
-- as the reported model run. Because the original split was created interactively,
-- individual member assignments (and therefore the exact metrics) may differ slightly
-- from the numbers in results/python_modeling_results.md.

CREATE OR REPLACE TABLE high_cost_model_dataset AS
WITH ranked_2009 AS (
  SELECT member_id,
         total_cost AS total_cost_2009,
         ROW_NUMBER() OVER (ORDER BY total_cost DESC, member_id) AS cost_rank,
         COUNT(*) OVER () AS members_2009
  FROM member_year
  WHERE year = 2009
),
target AS (
  SELECT member_id, total_cost_2009,
         CASE WHEN cost_rank <= CEIL(members_2009 * 0.10) THEN 1 ELSE 0 END
           AS high_cost_top_10_2009
  FROM ranked_2009
),
features AS (
  SELECT member_id,
         age AS age_2008,
         sex AS sex_2008,
         esrd_flag AS esrd_flag_2008,
         cc_alzheimers, cc_chf, cc_ckd, cc_cancer, cc_copd, cc_depression,
         cc_diabetes, cc_ischemic_heart, cc_osteoporosis, cc_ra_oa, cc_stroke,
         chronic_count AS chronic_count_2008,
         ip_stays AS ip_stays_2008,
         op_visits AS op_visits_2008,
         rx_fills AS rx_fills_2008,
         medical_paid AS medical_paid_2008,
         rx_total_cost AS rx_total_cost_2008,
         total_cost AS total_cost_2008
  FROM member_year
  WHERE year = 2008
),
joined AS (
  SELECT f.*, t.high_cost_top_10_2009, t.total_cost_2009
  FROM target t
  INNER JOIN features f ON t.member_id = f.member_id
),
split AS (
  SELECT *,
         ROW_NUMBER() OVER (
           PARTITION BY high_cost_top_10_2009
           ORDER BY SHA2(member_id, 256), member_id
         ) AS split_rank,
         COUNT(*) OVER (PARTITION BY high_cost_top_10_2009) AS class_n
  FROM joined
)
SELECT * EXCEPT (split_rank, class_n),
       CASE WHEN split_rank <= CEIL(class_n * 0.20) THEN 'TEST' ELSE 'TRAIN' END
         AS data_split
FROM split;

-- Check: expect TEST 22,908 / 2,291 positives and TRAIN 91,630 / 9,163 positives.
SELECT data_split, COUNT(*) AS members,
       SUM(high_cost_top_10_2009) AS high_cost_members,
       ROUND(100.0 * AVG(high_cost_top_10_2009), 2) AS prevalence_pct
FROM high_cost_model_dataset
GROUP BY data_split
ORDER BY data_split;
