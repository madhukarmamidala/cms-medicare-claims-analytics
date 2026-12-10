# Python Models

Both scripts are Databricks notebook source files. They need `spark`, pandas, NumPy, scikit-learn and Matplotlib, and they read from tables built by the SQL pipeline.

| Script | Reads | Built by |
|---|---|---|
| `01_high_cost_member_prediction.py` | `high_cost_model_dataset` | `sql/04a_build_high_cost_model_dataset.sql` |
| `02_adjusted_chronic_condition_costs.py` | `member_year` | `sql/04_member_year.sql` |

## Regression A: predicting next year's high-cost members

**Question:** Using only 2008 data, can I rank members so the ones who end up in the top 10% of 2009 cost appear first?

- **Target:** `high_cost_top_10_2009`, top 10% of 2009 `total_cost`.
- **Features (2008):** age, sex, ESRD, 11 chronic-condition flags, condition count, inpatient stays, outpatient visits, prescription fills, medical paid, prescription cost.
- **Model:** logistic regression with median imputation, standard scaling and one-hot sex.
- **Baseline:** rank by 2008 total cost. This is what a payer gets by flagging last year's high-cost members.
- **Split:** stratified 80/20 (91,630 train / 22,908 test, 10% prevalence each).

| Metric (test set) | 2008 cost baseline | Logistic regression |
|---|---:|---:|
| ROC-AUC | 78.63% | **80.96%** |
| Capture at 5% review capacity (1,146 members) | 19.29% (442) | **23.79% (545)** |
| Precision at 5% | 38.57% | **47.56%** |
| Capture = precision at 10% (2,291 members) | 33.00% (756) | **38.45% (881)** |

*Capture* is the share of all actual high-cost members found in the reviewed list. *Precision* is the share of the reviewed list that turned out to be high-cost. At 10% review capacity the two are equal by construction, because the number reviewed equals the number of actual high-cost members.

At realistic care-management capacity (5%), the model finds 103 more high-cost members than the baseline, a 23% gain. The strongest drivers are prior prescription cost, outpatient visits, ischemic heart disease, prior medical cost and diabetes.

**Reproduction:** with the deterministic split in `04a`, the same code gives ROC-AUC 81.49% vs. 79.02% and 5% capture of 25.49% vs. 20.03%. That's the same conclusion, with small differences from test-set membership.

## Regression B: adjusted cost of each chronic condition

**Question:** How much extra annual cost is associated with each condition once the other conditions, age and ESRD are held constant?

- **Population:** 116,352 members in 2008. **Outcome:** `total_cost`. **Model:** multiple linear regression.
- **Fit:** R² 0.4004, RMSE $7,862.66, intercept $522.57. 5-fold cross-validated R² is 0.39–0.41, so the fit holds out of sample.
- With heteroskedasticity-robust standard errors, all 11 condition coefficients are significant (p ≤ 0.001). Age is not (p = 0.32).

| Condition | Members | Unadjusted difference | Adjusted extra cost | Aggregate adjusted cost |
|---|---:|---:|---:|---:|
| Chronic Kidney Disease | 18,686 | $13,550 | $5,742 | $107.3M |
| COPD | 15,743 | $12,595 | $5,139 | $80.9M |
| CHF | 33,155 | $9,246 | $2,077 | $68.9M |
| Ischemic Heart Disease | 48,942 | $7,698 | $981 | $48.0M |
| Alzheimer's | 22,410 | $8,552 | $1,864 | $41.8M |
| Depression | 24,840 | $7,716 | $1,679 | $41.7M |
| Stroke / TIA | 5,223 | $14,908 | $6,141 | $32.1M |
| Diabetes | 44,060 | $7,797 | $661 | $29.1M |
| Cancer | 7,415 | $10,020 | $3,860 | $28.6M |
| RA / Osteoarthritis | 17,916 | $7,229 | $1,251 | $22.4M |
| Osteoporosis | 20,177 | $5,189 | $282 | $5.7M |

The gap between the unadjusted and adjusted columns is the main insight. Most of the raw cost difference for common conditions like diabetes and ischemic heart disease comes from the other conditions those members also have. *Aggregate adjusted cost* is the adjusted coefficient × the number of members. It shows where cost is concentrated. It is **not** an estimate of achievable savings.

## Next steps

- Log-transform the skewed cost features in Regression A, report calibration, and compare against a gradient-boosted model.
- Use cross-validation instead of a single split for Regression A.
- Fit Regression B with a log-link or two-part model to handle the skew in cost (median $1,880 vs. mean $5,051).

## Data note

DE-SynPUF is synthetic CMS data for training and portfolio use. Results don't describe real beneficiaries.
