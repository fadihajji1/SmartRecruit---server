# CV/job matching evaluation plan

## Purpose

Evaluate whether the match indicator retrieves relevant job descriptions for a CV. This is a relevance-ranking task, not a prediction of who will be hired or succeed at work.

## Pair relevance rubric

Reviewers compare a CV with one job description and assign one grade. They should cite the CV and job evidence that supports the grade.

| Grade | Meaning |
| --- | --- |
| 0 | No relevant overlap for the role. |
| 1 | Limited overlap; only transferable or peripheral evidence. |
| 2 | Meaningful overlap with several core requirements, with material gaps. |
| 3 | Strong evidence for most stated core requirements. |

Only requirements actually stated in the job description count. Do not infer suitability from writing style, name, photograph, age, gender, nationality, disability, family status, or other personal characteristics. An absent detail in a CV is unknown unless the CV clearly states it is absent.

## Annotation and data handling

- Use two independent reviewers familiar with the role family; adjudicate disagreements and keep both original grades.
- Ask reviewers to grade evidence and requirements, not past hiring decisions, interview outcomes, or recruiter preferences.
- Remove direct identifiers from annotation copies where feasible. Limit access to source CVs, set a retention period, and document the approved purpose before collecting examples.
- Include varied role families, seniority levels, French, English, Arabic, mixed-language documents, and extraction/OCR quality representative of expected use.
- Record job family, language, seniority, extraction quality, rubric version, reviewer grade, and evidence spans. Avoid storing demographic attributes in the model dataset; assess fairness only through an approved, privacy-protective process.

## Evaluation design

- Keep all examples from the same candidate and the same job posting in a single split to prevent leakage. Use a held-out set that was not used to choose weights, ontology entries, prompts, or thresholds.
- Compare the current scorer against TF-IDF-only, skill-coverage-only, and semantic-only baselines. Evaluate Recall@K and NDCG@K, plus score stability under harmless CV formatting and language variation.
- Report results overall and by role family, seniority, language, and extraction quality. Include the number of examples in each group and uncertainty; do not publish a group metric from a handful of examples as a reliable conclusion.
- Review false high matches and false low matches with recruiters and candidate advocates before changing the model. Keep a dated evaluation report for every scoring change.
- Monitor ranking quality, fallback frequency, parse failures, and user feedback after release. The score remains advisory; hiring-stage decisions remain with people.

## When to train

Do not train on hiring outcomes just because those labels are available. Consider supervised learning only if the relevance dataset is large and representative enough, labels are consistent, the held-out evaluation shows a meaningful improvement over the current baseline, and segment/error reviews do not reveal unacceptable harms. Otherwise keep improving the explainable matching rules and evidence display.
