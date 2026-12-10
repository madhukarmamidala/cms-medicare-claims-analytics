# Databricks notebook source
# Regression A — High-Cost Member Prediction
#
# Purpose:
# Predict which members will be in the top 10% of 2009 total healthcare
# costs using 2008 member characteristics, utilization, and cost features.
#
# Source table: ban586.default.high_cost_model_dataset
#   (built by sql/04a_build_high_cost_model_dataset.sql)
# Target: high_cost_top_10_2009
# Method: Logistic Regression
#
# Runtime: Databricks notebook / cluster with pandas, NumPy, and scikit-learn.

# COMMAND ----------
import pandas as pd
import numpy as np

from math import ceil
from sklearn.compose import ColumnTransformer
from sklearn.impute import SimpleImputer
from sklearn.preprocessing import StandardScaler, OneHotEncoder
from sklearn.pipeline import Pipeline
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import roc_auc_score
import matplotlib.pyplot as plt

TABLE_NAME = "ban586.default.high_cost_model_dataset"
TARGET = "high_cost_top_10_2009"

numeric_features = [
    "age_2008",
    "esrd_flag_2008",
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
    "chronic_count_2008",
    "ip_stays_2008",
    "op_visits_2008",
    "rx_fills_2008",
    "medical_paid_2008",
    "rx_total_cost_2008"
]

categorical_features = ["sex_2008"]
baseline_column = "total_cost_2008"

required_columns = (
    ["member_id", "data_split", TARGET, baseline_column]
    + numeric_features
    + categorical_features
)

# Load only required columns from the Databricks table.
pdf = (
    spark.table(TABLE_NAME)
    .select(*required_columns)
    .toPandas()
)

# Standardize split labels.
pdf["data_split"] = (
    pdf["data_split"].astype(str).str.strip().str.upper()
)

# Separate training and testing populations.
train_df = pdf[pdf["data_split"] == "TRAIN"].copy()
test_df = pdf[pdf["data_split"] == "TEST"].copy()

print("Total records:", len(pdf))
print("Training records:", len(train_df))
print("Testing records:", len(test_df))
print("Duplicate member IDs:", pdf["member_id"].duplicated().sum())
print("Missing target values:", pdf[TARGET].isna().sum())
print("Missing baseline costs:", pdf[baseline_column].isna().sum())

print("\nTarget distribution:")
display(
    pdf.groupby("data_split")[TARGET]
       .agg(["count", "sum", "mean"])
       .reset_index()
)

assert len(train_df) == 91630
assert len(test_df) == 22908
assert pdf["member_id"].is_unique
assert pdf[TARGET].notna().all()
assert pdf[baseline_column].notna().all()
assert set(pdf[TARGET].unique()).issubset({0, 1})

print("Dataset validation passed.")

# COMMAND ----------
# Cell 2 — Prepare features and preprocessing

# Target labels.
y_train = train_df[TARGET].astype(int)
y_test = test_df[TARGET].astype(int)

# Features: 2008 data only.
X_train = train_df[numeric_features + categorical_features].copy()
X_test = test_df[numeric_features + categorical_features].copy()

# Numeric conversion.
for col in numeric_features:
    X_train[col] = pd.to_numeric(X_train[col], errors="coerce")
    X_test[col] = pd.to_numeric(X_test[col], errors="coerce")

# Categorical values.
for col in categorical_features:
    X_train[col] = X_train[col].astype("string")
    X_test[col] = X_test[col].astype("string")

# Numeric pipeline: median imputation and standardization.
numeric_pipeline = Pipeline(steps=[
    ("imputer", SimpleImputer(strategy="median")),
    ("scaler", StandardScaler())
])

# Categorical pipeline: most-frequent imputation and one-hot encoding.
categorical_pipeline = Pipeline(steps=[
    ("imputer", SimpleImputer(strategy="most_frequent")),
    ("encoder", OneHotEncoder(
        handle_unknown="ignore",
        drop="first"
    ))
])

# Combine preprocessing.
preprocessor = ColumnTransformer(
    transformers=[
        ("num", numeric_pipeline, numeric_features),
        ("cat", categorical_pipeline, categorical_features)
    ]
)

print("Number of numeric features:", len(numeric_features))
print("Number of categorical features:", len(categorical_features))
print("Training features:", X_train.shape)
print("Testing features:", X_test.shape)

# COMMAND ----------
# Cell 3 — Train logistic regression

logistic_model = Pipeline(steps=[
    ("preprocess", preprocessor),
    ("classifier", LogisticRegression(
        max_iter=3000,
        solver="lbfgs",
        random_state=42
    ))
])

# Fit only on the TRAIN dataset.
logistic_model.fit(X_train, y_train)

# Predict probability of being high-cost in 2009.
logistic_probabilities = logistic_model.predict_proba(X_test)[:, 1]

print("Logistic regression training completed.")
print("Training members:", len(X_train))
print("Testing members:", len(X_test))
print("Test probabilities generated:", len(logistic_probabilities))

# COMMAND ----------
# Cell 4 — Compare the model against the baseline

def calculate_ranking_metrics(y_true, scores, member_ids):
    results = {}

    ranking = pd.DataFrame({
        "member_id": member_ids.astype(str).values,
        "actual": np.asarray(y_true, dtype=int),
        "score": np.asarray(scores, dtype=float)
    })

    ranking = ranking.sort_values(
        ["score", "member_id"],
        ascending=[False, True],
        kind="mergesort"
    ).reset_index(drop=True)

    total_actual_high_cost = int(ranking["actual"].sum())

    if total_actual_high_cost == 0:
        raise ValueError("No positive high-cost members in TEST.")

    for fraction in [0.05, 0.10]:
        review_count = ceil(len(ranking) * fraction)
        reviewed = ranking.head(review_count)

        captured = int(reviewed["actual"].sum())

        capture_rate = captured / total_actual_high_cost
        precision = captured / review_count

        results[f"members_reviewed_{int(fraction*100)}pct"] = review_count
        results[f"capture_{int(fraction*100)}pct"] = capture_rate
        results[f"precision_{int(fraction*100)}pct"] = precision

    return results


# Model scores.
model_metrics = calculate_ranking_metrics(
    y_test,
    logistic_probabilities,
    test_df["member_id"]
)

# Baseline scores: last year's cost only.
baseline_scores = test_df[baseline_column].astype(float).values

baseline_metrics = calculate_ranking_metrics(
    y_test,
    baseline_scores,
    test_df["member_id"]
)

# ROC-AUC for both approaches.
model_auc = roc_auc_score(y_test, logistic_probabilities)
baseline_auc = roc_auc_score(y_test, baseline_scores)

comparison = pd.DataFrame([
    {
        "Model": "2008 cost ranking (Baseline)",
        "ROC_AUC": baseline_auc,
        **baseline_metrics
    },
    {
        "Model": "Logistic Regression",
        "ROC_AUC": model_auc,
        **model_metrics
    }
])

percentage_columns = [
    "ROC_AUC",
    "capture_5pct",
    "capture_10pct",
    "precision_5pct",
    "precision_10pct"
]

comparison_display = comparison.copy()

for col in percentage_columns:
    comparison_display[col] = (
        comparison_display[col] * 100
    ).round(2)

display(comparison_display)
print("Actual high-cost members in TEST:", int(y_test.sum()))

# COMMAND ----------
# Cell 5 — Build the capture/lift chart

def build_capture_curve(y_true, scores, member_ids, method_name):
    ranking = pd.DataFrame({
        "member_id": np.asarray(member_ids).astype(str),
        "actual": np.asarray(y_true, dtype=int),
        "score": np.asarray(scores, dtype=float)
    })

    # Highest score first; deterministic tie-breaking.
    ranking = ranking.sort_values(
        ["score", "member_id"],
        ascending=[False, True]
    ).reset_index(drop=True)

    total_members = len(ranking)
    total_high_cost = int(ranking["actual"].sum())

    if total_high_cost == 0:
        raise ValueError("No actual high-cost members in TEST.")

    ranking["cumulative_high_cost"] = ranking["actual"].cumsum()
    points = []

    # Calculate capture at each review-capacity percentage.
    for pct in range(1, 101):
        review_count = ceil(total_members * pct / 100)

        captured = int(
            ranking.loc[review_count - 1, "cumulative_high_cost"]
        )

        capture_pct = 100 * captured / total_high_cost

        points.append({
            "method": method_name,
            "members_reviewed_pct": pct,
            "members_reviewed": review_count,
            "high_cost_captured": captured,
            "capture_rate_pct": capture_pct
        })

    return pd.DataFrame(points)


logistic_curve = build_capture_curve(
    y_test,
    logistic_probabilities,
    test_df["member_id"],
    "Logistic Regression"
)

baseline_curve = build_capture_curve(
    y_test,
    baseline_scores,
    test_df["member_id"],
    "2008 Cost Baseline"
)

capture_results = pd.concat(
    [baseline_curve, logistic_curve],
    ignore_index=True
)

plt.figure(figsize=(10, 6))

for method in ["2008 Cost Baseline", "Logistic Regression"]:
    subset = capture_results[capture_results["method"] == method]
    plt.plot(
        subset["members_reviewed_pct"],
        subset["capture_rate_pct"],
        linewidth=2.5,
        label=method
    )

# Random-ranking reference.
plt.plot(
    [0, 100],
    [0, 100],
    linestyle="--",
    linewidth=1.5,
    label="Random Ranking"
)

# Highlight 5% and 10% review capacity.
for review_pct in [5, 10]:
    plt.axvline(review_pct, linestyle=":", linewidth=1)

    for method in ["2008 Cost Baseline", "Logistic Regression"]:
        point = capture_results[
            (capture_results["method"] == method) &
            (capture_results["members_reviewed_pct"] == review_pct)
        ].iloc[0]

        plt.scatter(
            review_pct,
            point["capture_rate_pct"],
            s=65,
            zorder=5
        )

        plt.annotate(
            f'{point["capture_rate_pct"]:.1f}%',
            (review_pct, point["capture_rate_pct"]),
            xytext=(7, 7),
            textcoords="offset points",
            fontsize=9
        )

plt.title(
    "High-Cost Member Capture: Logistic Regression vs. Baseline",
    fontsize=13
)
plt.xlabel("Percentage of Members Reviewed (%)")
plt.ylabel("Percentage of Actual 2009 High-Cost Members Captured (%)")
plt.xlim(0, 100)
plt.ylim(0, 105)
plt.grid(alpha=0.25)
plt.legend()
plt.tight_layout()
plt.show()

# COMMAND ----------
# Cell 6 — Verify the exact capture counts

key_points = capture_results[
    capture_results["members_reviewed_pct"].isin([5, 10])
].copy()

key_points = key_points.rename(columns={
    "method": "Model",
    "members_reviewed_pct": "Review_Capacity_Pct",
    "members_reviewed": "Members_Reviewed",
    "high_cost_captured": "High_Cost_Members_Captured",
    "capture_rate_pct": "Capture_Rate_Pct"
})

display(
    key_points[
        [
            "Model",
            "Review_Capacity_Pct",
            "Members_Reviewed",
            "High_Cost_Members_Captured",
            "Capture_Rate_Pct"
        ]
    ].round(2)
)

# COMMAND ----------
# Cell 7 — Identify the strongest model drivers

feature_names = (
    logistic_model
    .named_steps["preprocess"]
    .get_feature_names_out()
)

coefficients = (
    logistic_model
    .named_steps["classifier"]
    .coef_[0]
)

drivers = pd.DataFrame({
    "feature": feature_names,
    "coefficient": coefficients
})

drivers["odds_ratio"] = np.exp(
    np.clip(drivers["coefficient"], -20, 20)
)

drivers["absolute_coefficient"] = drivers["coefficient"].abs()

drivers["interpretation"] = np.where(
    drivers["coefficient"] > 0,
    "Associated with higher predicted odds",
    "Associated with lower predicted odds"
)

top_drivers = (
    drivers
    .sort_values("absolute_coefficient", ascending=False)
    .head(5)
    [["feature", "coefficient", "odds_ratio", "interpretation"]]
)

display(top_drivers)
