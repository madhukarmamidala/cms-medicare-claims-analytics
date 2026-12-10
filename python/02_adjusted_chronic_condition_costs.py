# Databricks notebook source
# Regression B — Adjusted Cost of Each Chronic Condition
#
# Purpose:
# Estimate the additional annual healthcare cost associated with each
# chronic condition while controlling for other conditions, age, and ESRD.
#
# Population: 2008 beneficiaries
# Outcome: member_year.total_cost
# Method: Multiple Linear Regression
# Source table: ban586.default.member_year
#
# Runtime: Databricks notebook / cluster with pandas, NumPy, and scikit-learn.

# COMMAND ----------
import pandas as pd
import numpy as np

from sklearn.linear_model import LinearRegression
from sklearn.metrics import mean_squared_error

regb_features = [
    "cc_alzheimers",
    "cc_chf",
    "cc_ckd",
    "cc_cancer",
    "cc_copd",
    "cc_depression",
    "cc_diabetes",
    "cc_ischemic_heart",
    "cc_osteoporosis",
    "cc_ra_oa",
    "cc_stroke",
    "age",
    "esrd_flag"
]

regb_columns = ["member_id", "total_cost"] + regb_features

# Load only 2008 beneficiary-year records.
regb_df = (
    spark.table("ban586.default.member_year")
    .filter("year = 2008")
    .select(*regb_columns)
    .toPandas()
)

# Convert analytical fields to numeric.
for col in ["total_cost"] + regb_features:
    regb_df[col] = pd.to_numeric(
        regb_df[col],
        errors="coerce"
    )

print("2008 records:", len(regb_df))
print("Unique members:", regb_df["member_id"].nunique())
print("Duplicate members:", regb_df["member_id"].duplicated().sum())
print("Missing values:", regb_df[regb_columns].isna().sum().sum())

display(regb_df.head())

assert len(regb_df) == 116352
assert regb_df["member_id"].is_unique
assert regb_df[regb_columns].notna().all().all()

print("Regression B data validation passed.")

# COMMAND ----------
# Cell 9 — Train multiple linear regression

# Independent variables.
X_regb = regb_df[regb_features].astype(float)

# Dependent variable.
y_regb = regb_df["total_cost"].astype(float)

# Fit multiple linear regression.
regb_model = LinearRegression()
regb_model.fit(X_regb, y_regb)

# Predictions on the same 2008 analytical population.
regb_predictions = regb_model.predict(X_regb)

# Model performance.
regb_r2 = regb_model.score(X_regb, y_regb)
regb_rmse = np.sqrt(mean_squared_error(y_regb, regb_predictions))

print("Regression B completed.")
print("Population:", len(regb_df))
print("R-squared:", round(regb_r2, 4))
print("RMSE:", round(regb_rmse, 2))
print("Intercept:", round(regb_model.intercept_, 2))

# COMMAND ----------
# Cell 10 — Calculate adjusted condition costs

condition_names = {
    "cc_alzheimers": "Alzheimer's",
    "cc_chf": "CHF",
    "cc_ckd": "Chronic Kidney Disease",
    "cc_cancer": "Cancer",
    "cc_copd": "COPD",
    "cc_depression": "Depression",
    "cc_diabetes": "Diabetes",
    "cc_ischemic_heart": "Ischemic Heart Disease",
    "cc_osteoporosis": "Osteoporosis",
    "cc_ra_oa": "Rheumatoid Arthritis / Osteoarthritis",
    "cc_stroke": "Stroke / TIA"
}

condition_results = []

for feature, label in condition_names.items():
    # Adjusted coefficient from regression.
    adjusted_cost = float(
        regb_model.coef_[regb_features.index(feature)]
    )

    # Number of members with the condition.
    members = int(regb_df[feature].sum())

    # Unadjusted average cost difference.
    avg_with = regb_df.loc[
        regb_df[feature] == 1, "total_cost"
    ].mean()

    avg_without = regb_df.loc[
        regb_df[feature] == 0, "total_cost"
    ].mean()

    raw_difference = avg_with - avg_without

    # Aggregate adjusted cost = coefficient x members with the condition.
    # Shows where cost concentrates; it is not an estimate of achievable savings.
    aggregate_adjusted_cost = adjusted_cost * members

    condition_results.append({
        "condition": label,
        "members": members,
        "raw_cost_difference": raw_difference,
        "adjusted_extra_cost": adjusted_cost,
        "aggregate_adjusted_cost": aggregate_adjusted_cost
    })

regb_condition_table = pd.DataFrame(condition_results)

regb_condition_table = (
    regb_condition_table
    .sort_values("aggregate_adjusted_cost", ascending=False)
    .reset_index(drop=True)
)

display(
    regb_condition_table.round({
        "raw_cost_difference": 2,
        "adjusted_extra_cost": 2,
        "aggregate_adjusted_cost": 2
    })
)

# COMMAND ----------
# Cell 11 — Show the largest five adjusted cost drivers

top_5_adjusted_conditions = (
    regb_condition_table
    .head(5)
    .copy()
)

display(top_5_adjusted_conditions)

print(
    "Top adjusted cost driver:",
    top_5_adjusted_conditions.iloc[0]["condition"]
)

print(
    "Estimated regression R-squared:",
    round(regb_r2, 4)
)

# COMMAND ----------
# Cell 12 — Compare unadjusted and adjusted cost differences

import matplotlib.pyplot as plt
import numpy as np
from matplotlib.ticker import FuncFormatter

plot_df = (
    regb_condition_table
    .sort_values("adjusted_extra_cost", ascending=True)
    .copy()
)

labels = [
    f"{row.condition} (n={row.members:,})"
    for row in plot_df.itertuples()
]

positions = np.arange(len(plot_df))
bar_height = 0.36

fig, ax = plt.subplots(figsize=(12, 8))

bars_raw = ax.barh(
    positions - bar_height / 2,
    plot_df["raw_cost_difference"],
    height=bar_height,
    label="Unadjusted difference"
)

bars_adjusted = ax.barh(
    positions + bar_height / 2,
    plot_df["adjusted_extra_cost"],
    height=bar_height,
    label="Adjusted (Regression B)"
)

ax.xaxis.set_major_formatter(
    FuncFormatter(lambda x, _: f"${x:,.0f}")
)

ax.set_yticks(positions)
ax.set_yticklabels(labels)
ax.set_xlabel("Estimated extra annual cost per member (USD)")
ax.set_title(
    "Unadjusted vs. Adjusted Cost Difference by Chronic Condition",
    fontsize=13,
    pad=14
)

ax.legend(loc="lower right")
ax.grid(axis="x", alpha=0.25)

ax.bar_label(bars_raw, fmt="$%.0f", padding=3, fontsize=7)
ax.bar_label(bars_adjusted, fmt="$%.0f", padding=3, fontsize=7)

ax.set_xlim(0, plot_df["raw_cost_difference"].max() * 1.28)

plt.figtext(
    0.5,
    0.01,
    "Adjusted coefficients control for the other 10 conditions, age and ESRD. 2008 population.",
    ha="center",
    fontsize=9
)

plt.tight_layout(rect=[0, 0.04, 1, 1])
plt.show()
