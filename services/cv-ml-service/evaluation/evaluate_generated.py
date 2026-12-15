"""Run the scorer directly against the generated CV/job benchmark without API seeding."""
from __future__ import annotations

import csv
import json
import math
import os
import sys
import time
from pathlib import Path

os.environ.setdefault("CV_ML_API_KEY", "synthetic-benchmark-local")
os.environ.setdefault("DEV_MODE", "true")
HERE = Path(__file__).resolve().parent
SERVICE = HERE.parent
OUT = HERE / "generated"
sys.path.insert(0, str(SERVICE))
from app.main import evaluate  # noqa: E402


def gold(candidate: dict, job: dict) -> tuple[int, int, float, list[str]]:
    overlaps = [skill for skill in candidate["skills"].split("; ") if skill in job["skills"]]
    coverage = len(overlaps) / len(job["skills"])
    same = candidate["family"] == job["key"]
    family = next(x for x in JOBS if x["key"] == candidate["family"])
    adjacent = any(name in job["title"] for name in family["adjacent"])
    transfer = 1.0 if same else 0.45 if adjacent else 0.08
    years = int(candidate["years"])
    exp_fit = 1.0 if years == 0 and job["years"] == 0 else 0.25 if years == 0 else min(1.0, years / job["years"])
    education_fit = 1.0 if any(x in candidate["education"].lower() for x in ("degree", "diploma", "phd", "engineering")) else 0.4
    cert_fit = 0.7 if candidate["certifications"] else 0.2
    score = round(max(0, min(100, 65 * coverage + 15 * transfer + 10 * exp_fit + 5 * education_fit + 5 * cert_fit)))
    grade = 3 if score >= 72 else 2 if score >= 50 else 1 if score >= 28 else 0
    return score, grade, coverage, overlaps


def rank(values: list[float]) -> list[float]:
    order = sorted(enumerate(values), key=lambda x: x[1])
    result = [0.0] * len(values)
    i = 0
    while i < len(order):
        end = i + 1
        while end < len(order) and order[end][1] == order[i][1]:
            end += 1
        mean_rank = (i + end - 1) / 2 + 1
        for j in range(i, end):
            result[order[j][0]] = mean_rank
        i = end
    return result


def spearman(a: list[float], b: list[float]) -> float:
    x, y = rank(a), rank(b)
    mx, my = sum(x) / len(x), sum(y) / len(y)
    num = sum((u - mx) * (v - my) for u, v in zip(x, y))
    dx, dy = sum((u - mx) ** 2 for u in x), sum((v - my) ** 2 for v in y)
    return num / math.sqrt(dx * dy) if dx and dy else 0.0


def write_csv(path: Path, rows: list[dict]) -> None:
    with path.open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


PROFILES = json.loads((OUT / "synthetic-profiles.json").read_text(encoding="utf-8"))
JOBS = json.loads((OUT / "job-definitions.json").read_text(encoding="utf-8"))


def main() -> None:
    started = time.perf_counter()
    rows: list[dict] = []
    total = len(PROFILES) * len(JOBS)
    done = 0
    for candidate in PROFILES:
        text = (OUT / "cvs" / f"cv-{candidate['number']:03d}.txt").read_text(encoding="utf-8")
        for job in JOBS:
            expected, grade, coverage, overlaps = gold(candidate, job)
            result = evaluate(text, f"{job['title']}\n{job['description']}", include_coach=False)
            rows.append({
                "candidateId": candidate["candidateId"], "candidateFamily": candidate["family"],
                "candidateYears": candidate["years"], "jobId": job["key"], "jobTitle": job["title"],
                "jobFamily": job["key"], "expectedScore": expected, "expectedGrade": grade,
                "skillCoverageExpected": round(coverage, 3), "expectedOverlap": "; ".join(overlaps),
                "modelScore": result.compatibility_score, "textSimilarityScore": result.text_similarity_score,
                "skillCoverageScore": result.skill_coverage_score, "scoringMode": result.scoring_mode,
                "provider": "cv-ml-service direct evaluate", "modelMatched": "; ".join(result.matched_skills),
                "modelMissing": "; ".join(result.missing_skills), "fallbackUsed": False,
            })
            done += 1
            if done % 25 == 0:
                write_csv(OUT / "score-matrix.partial.csv", rows)
                print(f"Scored {done}/{total} CV/job pairs", flush=True)
    write_csv(OUT / "score-matrix.csv", rows)
    write_csv(OUT / "gold-estimates.csv", [{k: r[k] for k in ("candidateId", "candidateFamily", "jobId", "jobFamily", "expectedScore", "expectedGrade", "skillCoverageExpected", "expectedOverlap")} for r in rows])
    (OUT / "score-matrix.partial.csv").unlink(missing_ok=True)
    by_candidate: dict[str, list[dict]] = {}
    for row in rows:
        by_candidate.setdefault(row["candidateId"], []).append(row)
    correlations, top = [], []
    for group in by_candidate.values():
        correlations.append(spearman([r["expectedScore"] for r in group], [r["modelScore"] for r in group]))
        top.append(max(group, key=lambda r: r["modelScore"])["jobFamily"] == max(group, key=lambda r: r["expectedScore"])["jobFamily"])
    summary = {
        "syntheticBenchmark": True, "notHiringOutcomeValidation": True,
        "candidates": len(PROFILES), "jobs": len(JOBS), "pairs": len(rows),
        "scoringDeviceRequested": os.getenv("CV_ML_DEVICE", "cpu"),
        "runtimeSeconds": round(time.perf_counter() - started, 1),
        "overall": {
            "mae": round(sum(abs(r["modelScore"] - r["expectedScore"]) for r in rows) / len(rows), 2),
            "meanModelScore": round(sum(r["modelScore"] for r in rows) / len(rows), 2),
            "meanExpectedScore": round(sum(r["expectedScore"] for r in rows) / len(rows), 2),
            "spearman": round(sum(correlations) / len(correlations), 3),
            "topJobAccuracy": round(sum(top) / len(top), 3),
        },
        "byJobFamily": {},
        "largestScoreGaps": sorted(rows, key=lambda r: abs(r["modelScore"] - r["expectedScore"]), reverse=True)[:20],
    }
    for job in JOBS:
        subset = [r for r in rows if r["jobFamily"] == job["key"]]
        summary["byJobFamily"][job["key"]] = {
            "pairs": len(subset),
            "mae": round(sum(abs(r["modelScore"] - r["expectedScore"]) for r in subset) / len(subset), 2),
            "averageModel": round(sum(r["modelScore"] for r in subset) / len(subset), 2),
            "averageExpected": round(sum(r["expectedScore"] for r in subset) / len(subset), 2),
        }
    (OUT / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Finished {len(rows)} pairs in {summary['runtimeSeconds']}s on requested {summary['scoringDeviceRequested']} device; MAE={summary['overall']['mae']}, Spearman={summary['overall']['spearman']}, top-job accuracy={summary['overall']['topJobAccuracy']}")


if __name__ == "__main__":
    main()
