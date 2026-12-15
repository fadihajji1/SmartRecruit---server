# SmartRecruit CV ML Evaluator

A standalone Python/FastAPI microservice that adds a genuine, explainable NLP/ML method to SmartRecruit without replacing the existing Spring Boot candidate/CV service.

## What it does

- Receives extracted CV text and a target job description (the existing Java service already extracts uploaded files with Apache Tika).
- Uses the configured multilingual embedding model when `fastembed` is installed and the model is available; otherwise the scorer reports and uses TF-IDF fallback.
- Fits TF-IDF vocabulary and inverse-document-frequency weights on a fixed, versioned reference corpus plus the submitted job description. If the corpus file is missing, it falls back to fitting on the submitted CV/job pair.
- Computes cosine similarity between the two TF-IDF vectors.
- Detects skills from the versioned `app/resources/skills.json` English/French ontology and returns matched resume phrases as evidence.
- Calculates job-skill coverage and returns matched/missing skills, strengths and improvement areas.
- Exposes model information and a health endpoint.

## Important scientific limitation

This is an **unsupervised NLP / Machine Learning text-similarity system**. It is not a supervised classifier trained on hiring decisions, and it does not predict whether a person will be hired. TF-IDF learns statistical text features; cosine similarity compares the resulting vectors. The compatibility score is an explainable text-alignment indicator, not a hiring probability.

Do not claim accuracy, precision, recall, or validation against real recruitment outcomes until a representative, legally obtained and properly labelled dataset has been evaluated. Do not use protected characteristics or historical hiring decisions as unexamined labels.

## Run locally

Python 3.11+:

```bash
cd services/cv-ml-service
python -m venv .venv
# Windows PowerShell:
.venv\Scripts\Activate.ps1
# Linux/macOS:
# source .venv/bin/activate
pip install -r requirements.txt
uvicorn app.main:app --reload --port 8000
```

Swagger UI: http://localhost:8000/docs

Set `CV_ML_TEXT_WEIGHT` to a number from `0` to `1` to configure the text score share (default `0.75`); the remaining share is assigned to skill coverage. Invalid values stop startup. The response returns both weights and a `score_basis` clarification: this score measures textual alignment, not hiring probability. Model info and evaluate responses expose the reference corpus version.

## Evaluation

Run the illustrative labeled-pairs ranking harness from this directory with `python evaluate_model.py`. It calls the scoring function directly and reports Recall@3 and NDCG@3. Extend `tests/labeled_pairs.csv` with more `query_id` groups, one CV paired with several job descriptions, and human relevance grades from 0 (unrelated) to 3 (highly relevant). This small illustrative dataset is not a validation of hiring outcomes.

See [EVALUATION_PLAN.md](EVALUATION_PLAN.md) for the annotation rubric, dataset handling, and held-out evaluation plan.

Before tuning weights or training a model, use a larger, independently labeled evaluation set. Have at least two qualified reviewers grade each CV/job pair using a shared, job-related rubric; adjudicate disagreements; keep every CV and job posting confined to one data split; and report ranking metrics by role family, language, seniority, and document extraction quality. Do not use past hire/reject decisions as ground-truth relevance labels. Store only data with an approved purpose, access controls, and retention period. The score is advisory and must not make or automatically order hiring decisions.

## API

### Health
`GET /health`

### Model information
`GET /api/v1/model-info`

### Evaluate
`POST /api/v1/evaluate`

Request:

```json
{
  "resume_text": "Software engineer with Python, FastAPI, PostgreSQL, Docker and REST API experience. Built data processing projects...",
  "job_description": "We are looking for a Python developer with FastAPI, PostgreSQL, Docker, REST API and Kafka experience..."
}
```

Internal-service authentication: set `CV_ML_API_KEY` on the service and send the same value in the `X-API-Key` header. For local development without a key, explicitly set `DEV_MODE=true`; the service otherwise refuses to start.

## Docker

```bash
docker build -t smartrecruit-cv-ml .
docker run --rm -p 8000:8000 smartrecruit-cv-ml
```

## Deploy independently

Deploy this folder as its own Render Web Service using Docker:
- Root directory: `services/cv-ml-service`
- Dockerfile: `Dockerfile`
- Health check path: `/health`
- Add a strong `CV_ML_API_KEY` environment variable.
- Keep the service private or protect it with the API key.

## Spring Boot integration

The existing candidate-ai-service should continue to own authentication, CV upload/storage, ownership checks, and PDF/DOCX text extraction. After extracting CV text in its existing ATS scan flow, call this service with `resume_text` and `job_description`. Map the returned fields into the current analysis response, or persist the ML result alongside the existing heuristic analysis. Configure the service URL and API key through environment variables; never hardcode secrets.

## Suggested classroom explanation

"SmartRecruit uses an NLP-based Machine Learning microservice. It applies TF-IDF to transform CV and job-description text into numerical feature vectors, then uses cosine similarity to estimate textual relevance. A skill-coverage layer makes the output interpretable by showing matching and missing requirements. The model is unsupervised and does not claim to predict hiring outcomes."
