"""
Build the E-Commerce Delivery Intelligence analytical database.

Executes the SQL pipeline sequentially, starting with raw
data ingestion and ending with the final analytical dataset.
"""

import os
import time
from pathlib import Path

import duckdb


# Project paths
PROJECT_ROOT = Path(__file__).resolve().parent.parent
SQL_DIR = PROJECT_ROOT / "sql"
DATABASE_DIR = PROJECT_ROOT / "database"
DATABASE_PATH = DATABASE_DIR / "ecommerce.duckdb"
RAW_DATA_DIR = PROJECT_ROOT / "data" / "raw"


# SQL execution order
SQL_SCRIPTS = [
    "01_ingestion.sql",
    "02_data_quality.sql",
    "03_staging.sql",
    "04_order_features.sql",
    "05_geographical_features.sql",
    "06_analytical_dataset.sql",
]


def run_pipeline():
    """Execute the complete SQL transformation pipeline."""

    start_time = time.perf_counter()

    # Ensure relative SQL paths resolve correctly
    os.chdir(PROJECT_ROOT)

    # Check that source data is available
    if not RAW_DATA_DIR.is_dir():
        raise FileNotFoundError(
            "Raw data directory not found. "
            "Place the Olist CSV files inside data/raw/."
        )

    # Create database directory if necessary
    DATABASE_DIR.mkdir(parents=True, exist_ok=True)

    print("Starting analytical pipeline...\n")

    with duckdb.connect(str(DATABASE_PATH)) as con:

        con.execute("BEGIN TRANSACTION")

        try:
            for script in SQL_SCRIPTS:

                script_path = SQL_DIR / script

                print(f"Executing {script}...")

                sql = script_path.read_text(encoding="utf-8")

                con.execute(sql)

                print("Completed successfully.\n")

            # Validate the final analytical dataset
            result = con.execute("""
                SELECT
                    COUNT(*) AS total_orders,
                    COUNT(DISTINCT order_id) AS unique_orders,
                    SUM(is_late) AS late_orders,
                    AVG(is_late) * 100 AS late_percentage
                FROM analytics.order_delivery
            """).fetchone()

            total, unique, late, percentage = result

            if total == 0 or total != unique:
                raise ValueError(
                    "Validation failed: empty dataset "
                    "or duplicate order IDs."
                )

            if total != 96470 or late != 6534:
                raise ValueError(
                    "Validation failed: unexpected order counts "
                    "for the original Olist dataset."
                )

            con.execute("COMMIT")

        except Exception:
            con.execute("ROLLBACK")
            raise

    elapsed = time.perf_counter() - start_time

    print("=" * 45)
    print("PIPELINE COMPLETED SUCCESSFULLY")
    print("=" * 45)
    print(f"Total orders:       {total:,}")
    print(f"Unique orders:      {unique:,}")
    print(f"Late orders:        {late:,}")
    print(f"Late delivery rate: {percentage:.2f}%")
    print(f"Execution time:     {elapsed:.2f} seconds")


if __name__ == "__main__":
    run_pipeline()