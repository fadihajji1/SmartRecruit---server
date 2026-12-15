"""Render the completed benchmark JSON/CSV as a concise Markdown report."""
from __future__ import annotations

import json
from pathlib import Path

OUT = Path(__file__).resolve().parent / "generated"
api_summary = OUT / "summary-api.json"
is_api_run = api_summary.exists()
summary = json.loads((api_summary if is_api_run else OUT / "summary.json").read_text(encoding="utf-8"))

by_family = sorted(summary["byJobFamily"].items(), key=lambda item: item[1]["mae"], reverse=True)
family_table = "\n".join(
    f"| {key} | {value['pairs']} | {value['averageModel']} | {value['averageExpected']} | {value['mae']} |"
    for key, value in by_family
)
gap_table = "\n".join(
    f"| {row['candidateId']} | {row['candidateFamily']} | {row['jobFamily']} | {row['expectedScore']} | {row['modelScore']} | {abs(row['modelScore'] - row['expectedScore'])} |"
    for row in summary["largestScoreGaps"][:8]
)
report = f"""# Synthetic CV matching benchmark

This run is a synthetic rubric comparison, not validation against real hiring outcomes. The full matrix uses the same generated CV text that was uploaded as a PDF to each seeded candidate account.

## Run

- Recruiters: 4 fictional accounts
- Seeded jobs: {summary['jobs']} across 11 role families
- Candidates with uploaded CVs: {summary['candidates']}
- Scored CV/job pairs: {summary['pairs']}
- Scoring path: {summary.get('scoringPath', 'CV-ML evaluator')}
- CUDA execution provider: {', '.join(summary.get('executionProviders', ['CUDAExecutionProvider']))}
- Scoring time: {summary['runtimeSeconds']} seconds
- Fallback pairs: {summary['overall'].get('fallbackPairs', 0)}

## Agreement with the synthetic rubric

- Mean absolute score error: {summary['overall']['mae']} points
- Mean per-candidate rank correlation: {summary['overall']['spearman']}
- Top-job agreement: {summary['overall']['topJobAccuracy']}
- Mean model score: {summary['overall']['meanModelScore']}
- Mean rubric estimate: {summary['overall']['meanExpectedScore']}

## Error by job family

| Family | Pairs | Mean model | Mean expected | MAE |
| --- | ---: | ---: | ---: | ---: |
{family_table}

## Largest score gaps

| Candidate | Candidate family | Job family | Expected | Model | Gap |
| --- | --- | --- | ---: | ---: | ---: |
{gap_table}

The ontology was expanded to cover the role skills used in the benchmark. Job descriptions were also corrected to list every skill used by the independent rubric. All 11 descriptions now expose every benchmark skill to the matcher. The role score weights still differ: some fully matched compliance/mobile CVs remain well below their synthetic estimates, while unrelated CVs can score around 50 for customer support because language and documentation terms match. This points to calibration and evidence-quality problems; it does not show that the CV-ML system should be trained on this synthetic rubric.

## Recommended next step

Collect recruiter-reviewed CV/job relevance labels for real examples, including near-miss candidates, then calibrate the score and per-role weighting against those labels. The current results support a ranking signal for this constructed set (top-job agreement {summary['overall']['topJobAccuracy']}); absolute scores need empirical calibration before recruiters interpret them as a strength level.

Full pair-level detail is in `{ 'score-matrix-api.csv' if is_api_run else 'score-matrix.csv' }`; independent estimates are in `{ 'gold-estimates-api.csv' if is_api_run else 'gold-estimates.csv' }`.
"""
(OUT / ("summary-api.md" if is_api_run else "summary.md")).write_text(report, encoding="utf-8")
