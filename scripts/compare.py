"""Summarize the published ApacheBench measurements without network access."""
import csv
from pathlib import Path

source = Path(__file__).resolve().parents[1] / "evidence" / "results.csv"
with source.open(encoding="utf-8") as stream:
    rows = {r["run"]: r for r in csv.DictReader(stream)}

rates = {}
for name in ("C", "D"):
    row = rows[name]
    total, failed = int(row["requests"]), int(row["failures"])
    if not 0 <= failed <= total or total <= 0:
        raise ValueError("Invalid request counts")
    rates[name] = 100 * failed / total
    print(f"{name}: {total-failed}/{total} successful, {rates[name]:.1f}% failed")

if any(rows["C"][k] != rows["D"][k] for k in ("requests", "concurrency")):
    raise ValueError("Workloads differ")
print(f"Failure rate reduction: {rates['C']-rates['D']:.1f} percentage points")
