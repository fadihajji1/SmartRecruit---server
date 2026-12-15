# Synthetic CV matching benchmark

This run is a synthetic rubric comparison, not validation against real hiring outcomes. Each candidate/job score was produced by the project's CV-ML scorer on the GTX 1650. The full matrix uses the same generated CV text that was uploaded as a PDF to each seeded candidate account.

## Run

- Recruiters: 4 fictional accounts
- Seeded jobs: 11 across 11 role families
- Candidates with uploaded CVs: 100
- GPU-scored CV/job pairs: 1100
- CUDA execution provider: verified (`CUDAExecutionProvider`)
- Scoring time: 74.8 seconds
- Candidate ATS API smoke results: 25 pairs; the full matrix was scored directly through the GPU-backed CV-ML evaluator

## Agreement with the synthetic rubric

- Mean absolute score error: 10.55 points
- Mean per-candidate rank correlation: 0.466
- Top-job agreement: 1.0
- Mean model score: 32.6
- Mean rubric estimate: 27.88

## Error by job family

| Family | Pairs | Mean model | Mean expected | MAE |
| --- | ---: | ---: | ---: | ---: |
| customer_support | 100 | 46.87 | 26.28 | 23.59 |
| data_analyst | 100 | 37.02 | 27.0 | 13.76 |
| operations | 100 | 33.01 | 25.92 | 12.69 |
| product_design | 100 | 31.83 | 25.47 | 10.22 |
| devops | 100 | 30.96 | 25.11 | 9.63 |
| compliance | 100 | 28.83 | 24.84 | 9.45 |
| qa | 100 | 32.3 | 27.8 | 9.34 |
| full_stack | 100 | 29.47 | 33.72 | 7.21 |
| frontend | 100 | 29.19 | 31.75 | 6.76 |
| backend_java | 100 | 32.9 | 31.61 | 6.69 |
| mobile | 100 | 26.27 | 27.16 | 6.67 |

## Largest score gaps

| Candidate | Candidate family | Job family | Expected | Model | Gap |
| --- | --- | --- | ---: | ---: | ---: |
| BENCH-011 | frontend | customer_support | 12 | 47 | 35 |
| BENCH-082 | operations | operations | 98 | 63 | 35 |
| BENCH-091 | compliance | compliance | 98 | 64 | 34 |
| BENCH-020 | data_analyst | customer_support | 12 | 45 | 33 |
| BENCH-064 | product_design | product_design | 98 | 65 | 33 |
| BENCH-017 | frontend | customer_support | 20 | 51 | 31 |
| BENCH-029 | devops | customer_support | 12 | 43 | 31 |
| BENCH-056 | product_design | customer_support | 12 | 43 | 31 |

The ontology was expanded to cover the role skills used in the benchmark. Job descriptions were also corrected to list every skill used by the independent rubric. All 11 descriptions now expose every benchmark skill to the matcher. The role score weights still differ: a fully matched compliance CV scores 64 against a synthetic estimate of 98, while a frontend CV gets 47 for customer support against an estimate of 12 because common language/documentation terms count as matches. This points to calibration and evidence-quality problems; it does not show that the CV-ML system should be trained on this synthetic rubric.

## Recommended next step

Collect recruiter-reviewed CV/job relevance labels for real examples, including near-miss candidates, then calibrate the score and per-role weighting against those labels. The current results support a ranking signal for this constructed set (top-job agreement 1.0); absolute scores need empirical calibration before recruiters interpret them as a strength level.

Full pair-level detail is in `score-matrix.csv`; independent estimates are in `gold-estimates.csv`.
