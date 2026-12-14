# SmartRecruit CV ML Evaluator

A standalone Python/FastAPI microservice that adds a genuine, explainable NLP/ML method to SmartRecruit without replacing the existing Spring Boot candidate/CV service.

## What it does

- Receives extracted CV text and a target job description (the existing Java service already extracts uploaded files with Apache Tika).
- Learns TF-IDF vocabulary and inverse-document-frequency weights from the CV/job pair.
- Computes cosine similarity between the two TF-IDF vectors.
- Detects skills from an explicit, extendable English/French skill ontology.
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

Optional internal-service authentication: set `CV_ML_API_KEY` on the service and send the same value in the `X-API-Key` header. If the environment variable is not set, API-key checking is disabled (suitable only for local development).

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
