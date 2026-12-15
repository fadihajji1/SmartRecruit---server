"""Illustrative offline ranking check for the CV/job textual-alignment scorer."""
from __future__ import annotations

import csv
import math
import os
from collections import defaultdict
from pathlib import Path

# The standalone evaluator imports the scorer without starting an authenticated API.
os.environ.setdefault("DEV_MODE", "true")
from app.main import evaluate


def dcg(grades: list[int], k: int) -> float:
    return sum((2**grade - 1) / math.log2(rank + 2) for rank, grade in enumerate(grades[:k]))


def main() -> None:
    path = Path(__file__).parent / "tests" / "labeled_pairs.csv"
    queries: dict[str, list[tuple[int, int]]] = defaultdict(list)
    with path.open(encoding="utf-8", newline="") as dataset:
        for row in csv.DictReader(dataset):
            response = evaluate(row["resume_text"], row["job_description"])
            queries[row["query_id"]].append((response.compatibility_score, int(row["relevance"])))

    recalls: list[float] = []
    ndcgs: list[float] = []
    for candidates in queries.values():
        ranked = sorted(candidates, key=lambda item: item[0], reverse=True)
        relevant_count = sum(grade > 0 for _, grade in candidates)
        recalls.append(sum(grade > 0 for _, grade in ranked[:3]) / relevant_count if relevant_count else 0.0)
        ideal = sorted((grade for _, grade in candidates), reverse=True)
        best = dcg(ideal, 3)
        ndcgs.append(dcg([grade for _, grade in ranked], 3) / best if best else 0.0)

    print("| Metric | Value |")
    print("| --- | ---: |")
    print(f"| Recall@3 | {sum(recalls) / len(recalls):.3f} |")
    print(f"| NDCG@3 | {sum(ndcgs) / len(ndcgs):.3f} |")
    print(f"| Queries | {len(queries)} |")
    print("\nDataset is illustrative and does not validate hiring outcomes or predict hiring decisions.")


if __name__ == "__main__":
    main()
