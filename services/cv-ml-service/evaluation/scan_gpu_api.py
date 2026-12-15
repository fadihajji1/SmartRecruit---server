"""Score every seeded CV/job pair through the GPU-routed Candidate CV API."""
from __future__ import annotations

import csv
import json
import math
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from pathlib import Path
from urllib.error import HTTPError, URLError
from urllib.request import Request, urlopen

OUT = Path(__file__).resolve().parent / "generated"
IDENTITY = "http://identity-service:8080/api/v1"
CANDIDATE_API = "http://smartrecruit-candidate-ai-gpu:8080/api/v1"
CV_ML_API = "http://172.30.144.1:8000/api/v1"
PASSWORD = "Benchmark@SmartRecruit2026"
WORKERS = 4

CANDIDATES = json.loads((OUT / "candidates.json").read_text(encoding="utf-8"))
JOBS = json.loads((OUT / "jobs.json").read_text(encoding="utf-8"))
DEFINITIONS = json.loads((OUT / "job-definitions.json").read_text(encoding="utf-8"))
ROLE_BY_FAMILY = {item["key"]: item for item in DEFINITIONS}


def api(method: str, url: str, payload: dict | None = None, token: str | None = None) -> dict:
    headers = {"Accept": "application/json"}
    body = None
    if payload is not None:
        headers["Content-Type"] = "application/json"
        body = json.dumps(payload).encode("utf-8")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    for attempt in range(4):
        request = Request(url, data=body, headers=headers, method=method)
        try:
            with urlopen(request, timeout=180) as response:
                content = response.read()
                return json.loads(content) if content else {}
        except HTTPError as error:
            detail = error.read().decode("utf-8", "replace")
            if error.code >= 500 and attempt < 3:
                time.sleep(1 + attempt)
                continue
            raise RuntimeError(f"{method} {url} returned {error.code}: {detail}") from error
        except URLError as error:
            if attempt == 3:
                raise
            time.sleep(1 + attempt)
    raise RuntimeError(f"{method} {url} did not return")


def expected(candidate: dict, job: dict) -> tuple[int, int, float, str]:
    skills = [value for value in candidate["skills"].split("; ") if value]
    overlap = [skill for skill in skills if skill in job["requiredSkills"]]
    coverage = len(overlap) / len(job["requiredSkills"])
    same_family = candidate["family"] == job["benchmarkFamily"]
    adjacent_names = ROLE_BY_FAMILY[candidate["family"]]["adjacent"]
    adjacent = any(name in job["title"] for name in adjacent_names)
    transfer = 1.0 if same_family else 0.45 if adjacent else 0.08
    years = int(candidate["years"])
    required_years = int(job["requiredYears"])
    experience = 1.0 if years == 0 and required_years == 0 else 0.25 if years == 0 else min(1.0, years / required_years)
    education = 1.0 if any(word in candidate["education"].lower() for word in ("degree", "diploma", "phd", "engineering")) else 0.4
    certification = 0.7 if candidate["certifications"] else 0.2
    estimate = round(max(0, min(100, 65 * coverage + 15 * transfer + 10 * experience + 5 * education + 5 * certification)))
    grade = 3 if estimate >= 72 else 2 if estimate >= 50 else 1 if estimate >= 28 else 0
    return estimate, grade, coverage, "; ".join(overlap)


def benchmark_candidate_id(candidate: dict) -> str:
    return f"BENCH-{int(candidate['number']):03d}"


def rank(values: list[float]) -> list[float]:
    order = sorted(enumerate(values), key=lambda item: item[1])
    result = [0.0] * len(order)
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


def spearman(left: list[float], right: list[float]) -> float:
    a, b = rank(left), rank(right)
    mean_a, mean_b = sum(a) / len(a), sum(b) / len(b)
    numerator = sum((x - mean_a) * (y - mean_b) for x, y in zip(a, b))
    denom_a = sum((x - mean_a) ** 2 for x in a)
    denom_b = sum((y - mean_b) ** 2 for y in b)
    return numerator / math.sqrt(denom_a * denom_b) if denom_a and denom_b else 0.0


def write_csv(path: Path, rows: list[dict]) -> None:
    with path.open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def main() -> None:
    started = time.perf_counter()
    model_info = api("GET", f"{CV_ML_API}/model-info")
    execution_providers = model_info.get("embedding_execution_providers") or []
    if "CUDAExecutionProvider" not in execution_providers:
        raise RuntimeError(f"CUDA provider is not active in the CV-ML service: {execution_providers}")
    print(f"CV-ML execution providers: {execution_providers}", flush=True)
    sessions: dict[str, str] = {}
    for candidate in CANDIDATES:
        session = api("POST", f"{IDENTITY}/auth/login", {"email": candidate["email"], "password": PASSWORD})
        sessions[benchmark_candidate_id(candidate)] = session["accessToken"]
    print(f"Authenticated {len(sessions)} seeded candidates.", flush=True)

    tasks = [(candidate, job) for candidate in CANDIDATES for job in JOBS]
    rows: list[dict] = []
    completed = 0
    with ThreadPoolExecutor(max_workers=WORKERS) as pool:
        futures = {}
        for candidate, job in tasks:
            url = f"{CANDIDATE_API}/candidate/cvs/{candidate['cvId']}/ats-scan"
            payload = {"jobDescription": f"{job['title']}\n{job['description']}"}
            future = pool.submit(api, "POST", url, payload, sessions[benchmark_candidate_id(candidate)])
            futures[future] = (candidate, job)
        for future in as_completed(futures):
            candidate, job = futures[future]
            result = future.result()
            if completed == 0 and (
                result.get("provider") != "cv-ml-service"
                or result.get("fallbackUsed")
                or not str(result.get("scoringMode", "")).startswith("semantic+skills")
            ):
                raise RuntimeError(
                    "GPU semantic scorer was not used on the first API scan: "
                    f"provider={result.get('provider')} mode={result.get('scoringMode')} fallback={result.get('fallbackUsed')}"
                )
            score, grade, coverage, overlap = expected(candidate, job)
            rows.append({
                "candidateId": benchmark_candidate_id(candidate), "candidateEmail": candidate["email"],
                "candidateFamily": candidate["family"], "candidateYears": candidate["years"],
                "jobId": job["id"], "jobTitle": job["title"], "jobFamily": job["benchmarkFamily"],
                "expectedScore": score, "expectedGrade": grade, "skillCoverageExpected": round(coverage, 3),
                "expectedOverlap": overlap, "modelScore": float(result.get("score", 0)),
                "textSimilarityScore": result.get("textSimilarityScore"),
                "skillCoverageScore": result.get("skillCoverageScore"), "scoringMode": result.get("scoringMode"),
                "provider": result.get("provider"), "modelMatched": "; ".join(result.get("matchedKeywords") or []),
                "modelMissing": "; ".join(result.get("missingKeywords") or []), "fallbackUsed": result.get("fallbackUsed"),
                "semanticModel": result.get("semanticModel"),
            })
            completed += 1
            if completed % 25 == 0:
                write_csv(OUT / "score-matrix-api.partial.csv", rows)
                print(f"GPU API-scored pairs: {completed}/{len(tasks)}", flush=True)

    rows.sort(key=lambda row: (row["candidateId"], row["jobFamily"]))
    write_csv(OUT / "score-matrix-api.csv", rows)
    (OUT / "score-matrix-api.partial.csv").unlink(missing_ok=True)
    write_csv(OUT / "gold-estimates-api.csv", [{key: row[key] for key in ("candidateId", "candidateFamily", "jobId", "jobFamily", "expectedScore", "expectedGrade", "skillCoverageExpected", "expectedOverlap")} for row in rows])

    by_candidate: dict[str, list[dict]] = {}
    for row in rows:
        by_candidate.setdefault(row["candidateId"], []).append(row)
    correlations, top_hits = [], []
    for group in by_candidate.values():
        correlations.append(spearman([row["expectedScore"] for row in group], [row["modelScore"] for row in group]))
        top_hits.append(max(group, key=lambda row: row["modelScore"])["jobFamily"] == max(group, key=lambda row: row["expectedScore"])["jobFamily"])
    summary = {
        "syntheticBenchmark": True, "notHiringOutcomeValidation": True,
        "scoringPath": "GPU-routed candidate CV API backed by the native Windows CV-ML service",
        "executionProviders": execution_providers,
        "candidates": len(CANDIDATES), "jobs": len(JOBS), "pairs": len(rows),
        "runtimeSeconds": round(time.perf_counter() - started, 1),
        "overall": {
            "mae": round(sum(abs(row["modelScore"] - row["expectedScore"]) for row in rows) / len(rows), 2),
            "meanModelScore": round(sum(row["modelScore"] for row in rows) / len(rows), 2),
            "meanExpectedScore": round(sum(row["expectedScore"] for row in rows) / len(rows), 2),
            "spearman": round(sum(correlations) / len(correlations), 3),
            "topJobAccuracy": round(sum(top_hits) / len(top_hits), 3),
            "fallbackPairs": sum(bool(row["fallbackUsed"]) for row in rows),
        },
        "byJobFamily": {},
        "largestScoreGaps": sorted(rows, key=lambda row: abs(row["modelScore"] - row["expectedScore"]), reverse=True)[:20],
    }
    for job in JOBS:
        subset = [row for row in rows if row["jobFamily"] == job["benchmarkFamily"]]
        summary["byJobFamily"][job["benchmarkFamily"]] = {
            "pairs": len(subset),
            "mae": round(sum(abs(row["modelScore"] - row["expectedScore"]) for row in subset) / len(subset), 2),
            "averageModel": round(sum(row["modelScore"] for row in subset) / len(subset), 2),
            "averageExpected": round(sum(row["expectedScore"] for row in subset) / len(subset), 2),
        }
    (OUT / "summary-api.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"Complete: {len(rows)} API scores in {summary['runtimeSeconds']}s; MAE={summary['overall']['mae']}, rank={summary['overall']['spearman']}, top-job agreement={summary['overall']['topJobAccuracy']}", flush=True)


if __name__ == "__main__":
    main()
