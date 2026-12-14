from __future__ import annotations

import os
import re
import unicodedata
import secrets
from typing import Annotated

import numpy as np
from fastapi import Depends, FastAPI, Header, HTTPException
from pydantic import BaseModel, Field
from sklearn.feature_extraction.text import TfidfVectorizer
from sklearn.metrics.pairwise import cosine_similarity

APP_VERSION = "1.0.0"
API_KEY = os.getenv("CV_ML_API_KEY", "").strip()

app = FastAPI(
    title="SmartRecruit CV ML Evaluator",
    description=(
        "An independently deployable NLP/ML service. It uses TF-IDF feature "
        "learning and cosine similarity to compare a CV with a target job, "
        "then provides an explainable skill-coverage breakdown."
    ),
    version=APP_VERSION,
)


# Small, explainable skill ontology. Extend it as the application's job taxonomy grows.
SKILL_ALIASES: dict[str, tuple[str, ...]] = {
    "Python": ("python",),
    "Java": ("java",),
    "C#": ("c#", "c sharp", "csharp"),
    "JavaScript": ("javascript", "js"),
    "TypeScript": ("typescript",),
    "C++": ("c++",),
    "PHP": ("php",),
    "SQL": ("sql",),
    "Spring Boot": ("spring boot", "spring framework"),
    "FastAPI": ("fastapi",),
    "Django": ("django",),
    "Flask": ("flask",),
    " .NET": (".net", "dotnet", "asp.net"),
    "Angular": ("angular",),
    "React": ("react", "react.js"),
    "Vue.js": ("vue", "vue.js"),
    "Node.js": ("node.js", "nodejs"),
    "HTML": ("html",),
    "CSS": ("css",),
    "Flutter": ("flutter",),
    "Dart": ("dart",),
    "PostgreSQL": ("postgresql", "postgres"),
    "MySQL": ("mysql",),
    "MongoDB": ("mongodb",),
    "Redis": ("redis",),
    "Kafka": ("kafka", "apache kafka"),
    "Docker": ("docker",),
    "Kubernetes": ("kubernetes", "k8s"),
    "Git": ("git", "github", "gitlab"),
    "CI/CD": ("ci/cd", "continuous integration", "continuous delivery"),
    "AWS": ("aws", "amazon web services"),
    "Azure": ("azure",),
    "Machine Learning": ("machine learning", "apprentissage automatique"),
    "Deep Learning": ("deep learning", "apprentissage profond"),
    "NLP": ("nlp", "natural language processing", "traitement du langage naturel"),
    "TensorFlow": ("tensorflow",),
    "PyTorch": ("pytorch",),
    "Scikit-learn": ("scikit-learn", "sklearn"),
    "Pandas": ("pandas",),
    "NumPy": ("numpy",),
    "Data Analysis": ("data analysis", "analyse de données"),
    "Power BI": ("power bi",),
    "Tableau": ("tableau",),
    "Agile": ("agile",),
    "Scrum": ("scrum",),
    "Project Management": ("project management", "gestion de projet"),
    "REST API": ("rest api", "restful", "api rest"),
    "Microservices": ("microservices", "micro-services"),
    "Linux": ("linux",),
    "Communication": ("communication",),
    "Leadership": ("leadership",),
}


class EvaluationRequest(BaseModel):
    resume_text: str = Field(min_length=80, max_length=100_000)
    job_description: str = Field(min_length=30, max_length=30_000)


class EvaluationResponse(BaseModel):
    model_name: str
    model_type: str
    compatibility_score: int
    text_similarity_score: int
    skill_coverage_score: int
    detected_skills: list[str]
    matched_skills: list[str]
    missing_skills: list[str]
    strengths: list[str]
    improvement_areas: list[str]
    explanation: str
    limitations: list[str]


def require_api_key(
    x_api_key: Annotated[str | None, Header()] = None,
) -> None:
    if API_KEY and not secrets.compare_digest(x_api_key or "", API_KEY):
        raise HTTPException(status_code=401, detail="Invalid service API key")


def normalize(text: str) -> str:
    text = unicodedata.normalize("NFKD", text.lower())
    text = "".join(ch for ch in text if not unicodedata.combining(ch))
    return re.sub(r"\s+", " ", text).strip()


def find_skills(text: str) -> set[str]:
    normalized = normalize(text)
    found: set[str] = set()
    for canonical, aliases in SKILL_ALIASES.items():
        for alias in aliases:
            pattern = rf"(?<![a-z0-9]){re.escape(normalize(alias))}(?![a-z0-9])"
            if re.search(pattern, normalized):
                found.add(canonical.strip())
                break
    return found


def evaluate(resume_text: str, job_description: str) -> EvaluationResponse:
    resume = normalize(resume_text)
    job = normalize(job_description)

    # The vectorizer learns the vocabulary and inverse-document-frequency weights
    # from this CV/job pair. Cosine similarity measures their TF-IDF vector proximity.
    vectorizer = TfidfVectorizer(
        ngram_range=(1, 2),
        sublinear_tf=True,
        strip_accents="unicode",
        token_pattern=r"(?u)\b\w[\w+#.\-/]*\b",
        min_df=1,
    )
    try:
        matrix = vectorizer.fit_transform([resume, job])
        similarity = float(cosine_similarity(matrix[0:1], matrix[1:2])[0, 0])
    except ValueError:
        similarity = 0.0

    resume_skills = find_skills(resume)
    job_skills = find_skills(job)
    matched = sorted(resume_skills & job_skills)
    missing = sorted(job_skills - resume_skills)

    # The final score is a transparent composite, not a probability of being hired.
    skill_coverage = len(matched) / len(job_skills) if job_skills else 0.0
    text_score = int(round(np.clip(similarity, 0.0, 1.0) * 100))
    skill_score = int(round(skill_coverage * 100))
    compatibility = int(round(0.75 * text_score + 0.25 * skill_score))

    strengths: list[str] = []
    if matched:
        strengths.append(f"{len(matched)} relevant skill(s) detected: {', '.join(matched[:8])}.")
    if text_score >= 60:
        strengths.append("The CV uses terminology that is strongly aligned with the job description.")
    elif text_score >= 35:
        strengths.append("The CV contains some vocabulary related to the target role.")
    if not job_skills:
        strengths.append("Text similarity was evaluated; no catalogued technical skills were found in the job description.")

    improvements: list[str] = []
    if missing:
        improvements.append(f"Job skills not detected in the CV: {', '.join(missing[:12])}.")
    if text_score < 40:
        improvements.append("Make relevant project, responsibility, and experience descriptions more specific to this role.")
    if not resume_skills:
        improvements.append("Add a clearly labelled skills section using the technologies and methods you genuinely know.")
    if not improvements:
        improvements.append("Add measurable outcomes and concrete project examples to substantiate the listed experience.")

    return EvaluationResponse(
        model_name="SmartRecruit-TFIDF-Cosine-v1",
        model_type="Unsupervised NLP / Machine Learning (TF-IDF vectorization + cosine similarity)",
        compatibility_score=compatibility,
        text_similarity_score=text_score,
        skill_coverage_score=skill_score,
        detected_skills=sorted(resume_skills),
        matched_skills=matched,
        missing_skills=missing,
        strengths=strengths,
        improvement_areas=improvements,
        explanation=(
            f"The compatibility score combines TF-IDF text similarity ({text_score}/100, "
            f"weight 75%) and detected job-skill coverage ({skill_score}/100, weight 25%). "
            "It measures textual alignment with this specific job, not candidate quality "
            "or probability of hiring."
        ),
        limitations=[
            "This is an unsupervised text-similarity model, not a supervised hiring-outcome predictor.",
            "Skill detection uses an explicit vocabulary and may miss synonyms or skills expressed indirectly.",
            "A high score does not establish competence; recruiters must verify claims and assess candidates fairly.",
            "No demographic or protected attributes are used.",
        ],
    )


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok", "service": "smartrecruit-cv-ml-service", "version": APP_VERSION}


@app.get("/api/v1/model-info")
def model_info() -> dict[str, object]:
    return {
        "name": "SmartRecruit-TFIDF-Cosine-v1",
        "type": "Unsupervised NLP / Machine Learning",
        "algorithms": ["TF-IDF", "cosine similarity", "skill-coverage analysis"],
        "training_mode": "Vocabulary and IDF weights are fitted on each CV/job pair at inference time.",
        "supervised_training": False,
        "uses_hiring_outcomes": False,
    }


@app.post(
    "/api/v1/evaluate",
    response_model=EvaluationResponse,
    dependencies=[Depends(require_api_key)],
)
def evaluate_cv(payload: EvaluationRequest) -> EvaluationResponse:
    return evaluate(payload.resume_text, payload.job_description)
