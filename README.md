# E-Commerce Delivery Intelligence

**Python | SQL | DuckDB | Pandas | Scikit-learn | Statistical Modeling**

An end-to-end analytics and machine learning project investigating
delivery delays across 96,470 Brazilian e-commerce orders.

The project evaluates whether information available at payment
approval can help identify high-risk orders and prioritize
operational interventions.

## Key Results

- **2.91× lift** over random selection when reviewing the
  highest-risk 10% of orders.
- **29.1% of late deliveries identified** by reviewing only
  10% of orders in the chronological test set.
- **0.728 ROC-AUC** achieved by logistic regression.
- Late delivery rates increased from **4.6% to 9.7%** across
  increasing geographical distance groups.

![Cumulative Gains Curve](reports/figures/cumulative_gains.png)

## Business Implications

At 10% review capacity, logistic regression identified 206 of
708 late deliveries, compared with approximately 71 expected
under random selection.

The results support evaluating risk-based prioritization as
a tool for allocating limited operational resources.

## Project Overview

| Component | Implementation |
|---|---|
| Data pipeline | Automated ingestion of nine relational datasets |
| Database | Three-layer DuckDB architecture |
| Data quality | Integrity checks and documented cleaning policies |
| Feature engineering | Temporal, financial, physical and geographical features |
| Statistical analysis | Delivery performance and delay severity |
| Machine learning | Logistic regression and gradient boosting |
| Validation | Chronological holdout and expanding-window cross-validation |

## Model Performance

| Model | ROC-AUC | Average Precision | Lift@10% |
|---|---:|---:|---:|
| Baseline / Random Selection | 0.500 | 0.039 | 1.00× |
| Logistic Regression | **0.728** | **0.098** | **2.91×** |
| Gradient Boosting | 0.692 | 0.071 | 2.13× |

The models were trained on 67,957 historical orders and
evaluated on 18,356 subsequent orders.

Logistic regression also achieved the highest mean ROC-AUC
across four temporal validation folds.

Given the low prevalence of late deliveries, evaluation
emphasized risk ranking and operational lift alongside
traditional classification metrics.

## Explore the Project

| Resource | Description |
|---|---|
| [SQL Pipeline](sql/) | Ingestion, validation and feature engineering |
| [Data Quality Report](docs/data_quality.md) | Cleaning decisions and methodology |
| [Exploratory Analysis](notebooks/01_delivery_eda.ipynb) | Statistical analysis and visualizations |
| [Predictive Modeling](notebooks/02_delivery_prediction.ipynb) | Model development and evaluation |
| [Pipeline Automation](src/run_pipeline.py) | Automated database construction |

## Limitations

The analysis is restricted to historically delivered orders.
Geographical distances are estimated from postal areas, and
predictor availability at payment approval is assumed.

Operational results represent a retrospective prioritization
simulation. Actual reductions in delivery delays would require
a controlled intervention study.

## Reproduction

Developed using Python 3.14.6 on Windows.

Download the [Brazilian E-Commerce Public Dataset by Olist](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
and extract the nine CSV files into `data/raw/`.

From the repository root:

```powershell
py -3.14 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r requirements.txt
.\.venv\Scripts\python.exe src/run_pipeline.py
```

Run the notebooks using the project's virtual environment.

Both notebooks include saved outputs for convenient review
without local installation.

## Author

**Elior Harush**

M.Sc. Statistics student, Data Science Specialization  
University of Haifa

B.Sc. Biotechnology Engineering

[GitHub](https://github.com/EliorHarush)