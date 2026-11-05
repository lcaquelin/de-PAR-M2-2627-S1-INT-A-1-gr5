"""Land the legacy CSV export as bronze Parquet.

Bronze keeps what arrived: every row, every column, every value as text.
Types and cleaning belong to silver (lesson 5). Two exceptions, both in
ADR-0002:

- pwd, card_no and cvv are never read (ADR-0001).
- The CSV's unnamed first column is kept, renamed `_csv_index`, because
  BigQuery cannot read a column with no name.

Tables with a date are partitioned by day (`dt=YYYY-MM-DD`). The original
date column is kept unchanged; `dt` is only the partition key.

Usage:
    python ingestion/land_export.py ~/legacy_csv /path/to/out
then upload `out/bronze/` with `gcloud storage cp -r`.
"""

import argparse
import shutil
from pathlib import Path

import pandas as pd

SECRET_COLUMNS = {"pwd", "card_no", "cvv"}
CODEC = "snappy"


def read_table(src: Path, name: str) -> pd.DataFrame:
    path = src / f"{name}.csv"
    header = pd.read_csv(path, nrows=0).columns
    # Compared without spaces or case, so " card_no" or "PWD" cannot slip through.
    keep = [c for c in header if c.strip().lower() not in SECRET_COLUMNS]
    # dtype=str and keep_default_na=False: "00123" stays "00123" and an empty
    # field stays empty, exactly as in the file.
    df = pd.read_csv(path, usecols=keep, dtype=str, keep_default_na=False)
    return df.rename(columns={"Unnamed: 0": "_csv_index"})


def day_of(values: pd.Series) -> pd.Series:
    return values.str.slice(0, 10)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("src", type=Path, help="folder with the legacy CSV files")
    parser.add_argument("out", type=Path, help="local output folder")
    args = parser.parse_args()

    bronze = args.out / "bronze"
    shutil.rmtree(bronze, ignore_errors=True)
    tables = sorted(p.stem for p in args.src.glob("*.csv"))
    orders = read_table(args.src, "orders")
    order_day = orders.set_index("order_id")["order_date"]

    for name in tables:
        df = orders if name == "orders" else read_table(args.src, name)
        rows = len(df)
        if name == "orders":
            df = df.assign(dt=day_of(df["order_date"]))
        elif name == "order_items":
            # Order lines carry no date; they are filed under their order's day.
            df = df.assign(dt=day_of(df["order_id"].map(order_day)))
        elif name == "payment":
            df = df.assign(dt=day_of(df["created_at"]))

        target = bronze / name
        if "dt" in df.columns:
            assert df["dt"].str.len().eq(10).all(), f"{name}: a row has no day"
            df.to_parquet(
                target,
                partition_cols=["dt"],
                compression=CODEC,
                max_partitions=2000,
                # Above 1,024 open files the writer closes and reopens them,
                # splitting a day into several files.
                max_open_files=2000,
                basename_template="part-{i}.parquet",
                index=False,
            )
        else:
            target.mkdir(parents=True)
            df.to_parquet(target / "part-0.parquet", compression=CODEC, index=False)

        assert len(df) == rows, f"{name}: row count changed"
        print(f"{name}: {rows} rows, {len(df.columns)} columns")


if __name__ == "__main__":
    main()
