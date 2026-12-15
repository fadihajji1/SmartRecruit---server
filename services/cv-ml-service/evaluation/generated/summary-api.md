# Synthetic CV matching benchmark

This run is a synthetic rubric comparison, not validation against real hiring outcomes. The full matrix uses the same generated CV text that was uploaded as a PDF to each seeded candidate account.

## Run

- Recruiters: 4 fictional accounts
- Seeded jobs: 11 across 11 role families
- Candidates with uploaded CVs: 100
- Scored CV/job pairs: 1100
- Scoring path: GPU-routed candidate CV API backed by the native Windows CV-ML service
- CUDA execution provider: CUDAExecutionProvider, CPUExecutionProvider
- Scoring time: 46.4 seconds
- Fallback pairs: 0

## Agreement with the synthetic rubric

- Mean absolute score error: 10.86 points
- Mean per-candidate rank correlation: 0.466
- Top-job agreement: 1.0
- Mean model score: 33.06
- Mean rubric estimate: 27.88

## Error by job family

| Family | Pairs | Mean model | Mean expected | MAE |
| --- | ---: | ---: | ---: | ---: |
| customer_support | 100 | 47.35 | 26.28 | 24.11 |
| data_analyst | 100 | 37.43 | 27.0 | 14.01 |
| operations | 100 | 33.55 | 25.92 | 13.03 |
| product_design | 100 | 32.29 | 25.47 | 10.56 |
| devops | 100 | 31.46 | 25.11 | 10.09 |
| compliance | 100 | 29.31 | 24.84 | 9.83 |
| qa | 100 | 32.68 | 27.8 | 9.62 |
| full_stack | 100 | 29.92 | 33.72 | 7.22 |
| backend_java | 100 | 33.29 | 31.61 | 7.02 |
| mobile | 100 | 26.73 | 27.16 | 6.99 |
| frontend | 100 | 29.66 | 31.75 | 6.93 |

## Largest score gaps

| Candidate | Candidate family | Job family | Expected | Model | Gap |
| --- | --- | --- | ---: | ---: | ---: |
| BENCH-011 | frontend | customer_support | 12 | 50.0 | 38.0 |
| BENCH-020 | data_analyst | customer_support | 12 | 48.0 | 36.0 |
| BENCH-029 | devops | customer_support | 12 | 47.0 | 35.0 |
| BENCH-056 | product_design | customer_support | 12 | 47.0 | 35.0 |
| BENCH-082 | operations | operations | 98 | 63.0 | 35.0 |
| BENCH-038 | mobile | customer_support | 12 | 46.0 | 34.0 |
| BENCH-091 | compliance | compliance | 98 | 64.0 | 34.0 |
| BENCH-092 | full_stack | customer_support | 10 | 44.0 | 34.0 |

The ontology was expanded to cover the role skills used in the benchmark. Job descriptions were also corrected to list every skill used by the independent rubric. All 11 descriptions now expose every benchmark skill to the matcher. The role score weights still differ: some fully matched compliance/mobile CVs remain well below their synthetic estimates, while unrelated CVs can score around 50 for customer support because language and documentation terms match. This points to calibration and evidence-quality problems; it does not show that the CV-ML system should be trained on this synthetic rubric.

## Recommended next step

Collect recruiter-reviewed CV/job relevance labels for real examples, including near-miss candidates, then calibrate the score and per-role weighting against those labels. The current results support a ranking signal for this constructed set (top-job agreement 1.0); absolute scores need empirical calibration before recruiters interpret them as a strength level.

Full pair-level detail is in `score-matrix-api.csv`; independent estimates are in `gold-estimates-api.csv`.
