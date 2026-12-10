# Model Results

Results from the reported model run. Full context and interpretation are in [`../python/README.md`](../python/README.md).

## Regression A: high-cost member prediction (test set)

| Metric | 2008 cost baseline | Logistic regression |
|---|---:|---:|
| ROC-AUC | 78.63% | 80.96% |
| Top 5% capture rate | 19.29% | 23.79% |
| Top 5% precision | 38.57% | 47.56% |
| Top 10% capture rate (= precision) | 33.00% | 38.45% |

- Train / test members: 91,630 / 22,908. Actual high-cost members in test: 2,291.
- 5% review (1,146 members): 545 captured by the model vs. 442 by the baseline.
- 10% review (2,291 members): 881 captured by the model vs. 756 by the baseline.
- Re-run on the deterministic split in `sql/04a`: ROC-AUC 81.49% vs. 79.02%. 5% capture 25.49% vs. 20.03%. 10% capture 39.42% vs. 34.31%.

## Regression B: adjusted chronic-condition costs (2008)

- Members: 116,352. R² 0.4004 (5-fold CV: 0.39–0.41). RMSE $7,862.66. Intercept $522.57.

| Condition | Members | Unadjusted difference | Adjusted extra cost | Aggregate adjusted cost |
|---|---:|---:|---:|---:|
| Chronic Kidney Disease | 18,686 | $13,550.40 | $5,741.92 | $107,293,574 |
| COPD | 15,743 | $12,595.02 | $5,138.72 | $80,898,862 |
| CHF | 33,155 | $9,245.54 | $2,077.47 | $68,878,396 |
| Ischemic Heart Disease | 48,942 | $7,698.17 | $980.76 | $48,000,194 |
| Alzheimer's | 22,410 | $8,552.08 | $1,864.29 | $41,778,803 |
| Depression | 24,840 | $7,716.44 | $1,678.58 | $41,696,011 |
| Stroke / TIA | 5,223 | $14,907.67 | $6,140.95 | $32,074,180 |
| Diabetes | 44,060 | $7,796.53 | $660.61 | $29,106,612 |
| Cancer | 7,415 | $10,020.44 | $3,859.87 | $28,620,939 |
| Rheumatoid Arthritis / Osteoarthritis | 17,916 | $7,229.28 | $1,250.71 | $22,407,679 |
| Osteoporosis | 20,177 | $5,189.22 | $281.71 | $5,684,022 |

Adjusted estimates are associations, not causal effects. Aggregate adjusted cost is coefficient × members, not achievable savings.
