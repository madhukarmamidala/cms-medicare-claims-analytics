# Methodology and Limitations

## Analytical grain

The core table is `member_year`: one row per member per year (230,890 rows = 116,352 in 2008 + 114,538 in 2009). Inpatient claims are first collapsed from segments to stays, outpatient claims to one row per claim, and prescription events to member-year. Each is aggregated *before* it is joined to beneficiary-year records, so a member with many claims can't multiply rows or inflate costs. `05_validation.sql` confirms unique keys and reconciles stay and prescription totals to the raw sources to the cent.

## Cost definition

`total_cost` = `MEDREIMB_IP + MEDREIMB_OP + MEDREIMB_CAR` (Medicare reimbursement from the beneficiary summary file) + `rx_total_cost` (sum of `TOT_RX_CST_AMT` for prescription events with a service date in that year).

- **Mixed perspective.** The medical side is Medicare-paid only, while the drug side includes patient pay. Using plan-paid drug cost instead moves the top-10% share from 56.03% to 57.47% (2008) and from 48.04% to 49.21% (2009). The direction and conclusions are unchanged.
- **Negative reimbursements.** 63 member rows in 2008 and 70 in 2009 have negative inpatient or outpatient reimbursement (payment adjustments, as low as –$3,000). They are kept as recorded. Flooring them at zero changes no reported KPI at two decimals. See `01_data_quality_profile.sql`, section I.
- **Claims vs. summary file.** Medical cost comes from the beneficiary summary file, while utilization counts come from claims. These sources differ slightly. For example, 2008 inpatient claims total $255.2M vs. $257.6M in the summary file. `05_validation.sql` (V4) documents the gap.

## Ranking rules

Members are ranked within each year by `total_cost DESC, member_id`. The top 10% and top 5% are the first `CEIL(members × 0.10)` and `CEIL(members × 0.05)` rows. Each year's cohort is computed separately.

## Verified outputs

| Year | Members | Top 10% share | Top 5% share | Top-10% persistence into 2009 |
|---|---:|---:|---:|---:|
| 2008 | 116,352 | 56.03% | 40.36% | 33.53% (3,901 of 11,636) |
| 2009 | 114,538 | 48.04% | 33.04% | — |

All values reproduce exactly from the raw CSVs. Of the 11,636 members in the 2008 top decile, 72 have no 2009 record because they died in 2008.

## Interpretation cautions

- Spending concentration is descriptive. It doesn't explain why a member's cost is high.
- Condition and condition-pair costs are associations, not causal estimates. Pair rows overlap: a member with k conditions appears in k(k−1)/2 pairs.
- The readmission queries are exploratory. A formal 30-day rate needs a defined index-stay population, transfer handling, continuous enrollment and complete follow-up.
- Ranking by last year's cost is a baseline, not a prediction model. Regression A is the prospective model: 2008 features, 2009 outcome, evaluated on a held-out test set.
- DE-SynPUF is synthetic. Results don't describe real beneficiaries or real Medicare spending.
