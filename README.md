# Medicare Claims Analytics: Cost Concentration, Chronic Conditions & High-Cost Prediction

**Databricks SQL · Spark · Python (scikit-learn) · Databricks AI/BI**

I built a payer-style analytics pipeline on the CMS DE-SynPUF Medicare claims sample (116K members, 5.5M prescription events, 2008–2009). The pipeline goes from raw claims to a validated member-year table. On top of that table I answer five business questions in SQL and build two Python models: one predicts next year's high-cost members, and one estimates the adjusted cost of each chronic condition.

## Key findings

| | 2008 | 2009 |
|---|---:|---:|
| Members | 116,352 | 114,538 |
| Total cost | $587.69M | $625.92M |
| **Share of cost from top 10% of members** | **56.03%** | **48.04%** |
| Share of cost from top 5% of members | 40.36% | 33.04% |
| Avg. chronic conditions, top 10% vs. everyone else | 6.14 vs. 1.79 | 5.76 vs. 2.22 |

- **Spending is highly concentrated.** One in ten members accounts for about half of all annual cost.
- **High cost is mostly temporary.** Only **33.5%** of 2008's top-decile members (3,901 of 11,636) were still in the top decile in 2009. Two-thirds moved down. This is why ranking by last year's cost is a weak way to target care management.
- **Prediction beats that baseline.** A logistic regression on 2008 features ranks 2009 high-cost members better than 2008 cost alone: ROC-AUC 80.96% vs. 78.63%. At a 5% review capacity it finds 545 vs. 442 high-cost members, a 23% gain.
- **Some conditions cost far more than others after adjustment.** Controlling for the other ten conditions, age and ESRD, the largest adjusted extra annual costs per member are stroke/TIA (+$6,141), chronic kidney disease (+$5,742) and COPD (+$5,139). Diabetes, despite being very common, adds only +$661 once comorbidities are accounted for.

## Dashboard

I built the dashboard in Databricks AI/BI on top of the `member_year` table and the analysis queries in `sql/`.

### High-cost member analysis
Members, total cost, and the top 10% and top 5% cost share for each year, with the average chronic-condition count of high-cost members vs. everyone else.

![High-cost member analysis KPIs](assets/dashboard/high_cost_member_analysis_kpis.webp)

The 2008 cost distribution is heavily skewed. About three-quarters of members cost under $5K a year. High-cost members mostly have 5 or more chronic conditions, and average cost rises steeply with each added condition.

![Members by annual cost band, condition burden by cohort, and average cost by condition count](assets/dashboard/cost_band_and_condition_burden.webp)

### Chronic condition cost analysis
Average cost and the share of members with an inpatient stay both climb as chronic conditions accumulate. Members with any single condition cost about 2–6× as much on average as members without it. Stroke/TIA paired with COPD, cancer or CKD is the most expensive combination.

![Average cost and inpatient utilization by chronic-condition count](assets/dashboard/chronic_condition_cost_analysis.webp)

![Individual condition costs with vs. without, and highest-cost condition combinations](assets/dashboard/condition_costs_and_combinations.webp)

<details>
<summary>Full-size views of each chart</summary>

![Highest-cost chronic condition combinations](assets/dashboard/highest_cost_condition_pairs.webp)

![Inpatient utilization by chronic-condition count](assets/dashboard/inpatient_utilization_by_condition_count.webp)

![Average healthcare cost by chronic-condition count](assets/dashboard/avg_cost_by_condition_count.webp)

![Average healthcare cost with vs. without each chronic condition](assets/dashboard/avg_cost_with_vs_without_condition.webp)

</details>

The dashboard also has a top-20 member table, which is left out here because the repository doesn't publish member-level detail.

## Business questions

1. How concentrated is annual spending, and what share comes from the top 5% and 10% of members?
2. How does chronic-condition burden relate to cost and inpatient use?
3. Which individual conditions and condition pairs are associated with higher cost?
4. How is prescription spending distributed across members and drug codes?
5. What do inpatient claims suggest about 30-day readmissions?

## Approach

1. **Profile the data** (`01`): row counts, key uniqueness, missing values, claim segments, member-link integrity, negative payments.
2. **Model the grain** (`02`–`04`): collapse inpatient claim segments to stays, aggregate prescriptions to member-year, then join everything to one row per member per year. Fact tables are aggregated *before* joining, so costs can't fan out.
3. **Validate** (`05`): member-year keys are unique, and stay and prescription totals reconcile to the raw sources to the cent.
4. **Analyse** (`06`–`13`): cost concentration, high-cost persistence, condition burden, condition pairs, prescription spend, readmissions.
5. **Model** (`python/`): Regression A (high-cost prediction) and Regression B (adjusted condition costs).

### Cost definition

`member_year.total_cost` = Medicare inpatient + outpatient + carrier reimbursement (from the beneficiary summary files) + total prescription cost (from prescription drug events). Members are ranked within each year, ordered by `total_cost DESC, member_id` so ties break the same way every run. The top-N cut is `CEIL(members × N%)`.

The medical side counts what Medicare paid, while the drug side includes what the patient paid. Using plan-paid drug cost instead gives top-10% shares of 57.47% (2008) and 49.21% (2009), so the conclusions don't change. An earlier version of the dashboard summed all nine beneficiary payment fields and showed 63.87%. `12_q1_legacy_payment_definition_diagnostic.sql` keeps that query only to document the change.

## Reproducibility

The full SQL pipeline and both Python scripts were re-run end to end in Spark against the raw CSV files. Every figure in the Key Findings table reproduces exactly. So do the 33.53% persistence rate and Regression B (R² 0.4004).

The train/test split for Regression A is now built in SQL (`04a`). It's a deterministic, stratified 80/20 split with the same counts as the reported run (91,630 / 22,908, 10% prevalence each). Rebuilt this way, the model scores ROC-AUC 81.49% vs. 79.02% for the baseline. That's consistent with the reported 80.96% vs. 78.63%. The small difference comes from which members land in the test set.

## Repository structure

```text
.
├── sql/                      Databricks SQL pipeline (run in numeric order)
│   ├── 00_setup_from_tables.sql
│   ├── 01_data_quality_profile.sql
│   ├── 02_inpatient_stays.sql
│   ├── 03_member_rx_summary.sql
│   ├── 04_member_year.sql
│   ├── 04a_build_high_cost_model_dataset.sql
│   ├── 04b_build_chronic_condition_pair_profile.sql
│   ├── 05_validation.sql
│   ├── 06_high_cost_analysis.sql
│   ├── 07_chronic_condition_analysis.sql
│   ├── 08_prescription_analysis.sql
│   ├── 09_readmission_analysis.sql
│   ├── 10_q1_dashboard_metrics.sql
│   ├── 11_q1_high_cost_persistence.sql
│   ├── 12_q1_legacy_payment_definition_diagnostic.sql
│   ├── 13_q3_individual_condition_cost_comparison.sql
│   ├── 14_q1_q3_additional_validation.sql
│   └── 15_q1_2008_cost_concentration_check.sql
├── python/                   Regression A and B (Databricks notebook source)
├── results/                  Aggregate KPI output and model results
├── docs/                     Final report (PDF/DOCX) and methodology notes
├── assets/dashboard/         Databricks AI/BI dashboard screenshot
├── supplementary/            Earlier query exports and the requirements document
└── data/                     Download instructions (raw CSVs are not committed)
```

## How to run

1. Download the five CMS DE-SynPUF Sample 1 files (see [`data/README.md`](data/README.md)) and load them into a Databricks schema as:
   `2008_beneficiary_fixed`, `2009_beneficiary`, `inpatient_claims`, `outpatient_claims`, `prescription_drug_events`.
   The scripts assume the `ban586.default` schema. Find-and-replace it with your own.
2. Run the SQL files in numeric order (`00` → `15`). `04a` and `04b` build the two tables used by the Python models and by `14`.
3. Run `python/01_high_cost_member_prediction.py` and `python/02_adjusted_chronic_condition_costs.py` in a Databricks Python notebook.

## Limitations

- DE-SynPUF is **synthetic** data. Patterns are realistic in structure but don't describe real beneficiaries or real Medicare spending.
- Condition results are associations, not causal effects.
- The readmission queries are exploratory. A formal 30-day rate needs index-stay eligibility, transfer handling, continuous enrollment and complete follow-up windows.
- Regression A uses a single train/test split. Regression B fits a linear model to right-skewed cost data. See [`python/README.md`](python/README.md) for details and next steps.

More detail is in [`docs/methodology_and_limitations.md`](docs/methodology_and_limitations.md).

## Author

Madhukar Mamidala, MS Business Analytics, Northern Arizona University (BAN 586 capstone, 2026)
