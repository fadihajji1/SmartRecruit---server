import os

os.environ["CV_ML_API_KEY"] = "test"
os.environ["CV_LLM_ENABLED"] = "false"
os.environ["CV_SLM_ENABLED"] = "false"

from app import main

main._embedding_error = "disabled in unit tests"


def test_evidence_extractors():
    text = "AWS Certified Solutions Architect. Master degree. 5 years experience. French and English."
    assert main.extract_certifications(text)
    assert main.extract_education(text)
    assert main.extract_years_experience(text) == 5
    assert main.extract_languages(text) == ["French", "English"]


def test_skills_normalization_and_missing():
    skills = main.find_skills("Python and PostgreSQL")
    assert "Python" in skills
    assert "PostgreSQL" in skills
    normalized = main.normalize_for_similarity("developpement logiciel et gestion de projet")
    assert "software" in normalized and "project" in normalized
    result = main.evaluate("Experienced Python developer. " * 8, "Seeking Python and Kubernetes. " * 4)
    assert "Python" in result.matched_skills
    assert "Kubernetes" in result.missing_skills


def test_evaluation_schema_bounds_and_details():
    result = main.evaluate("Python developer with 5 years experience and a Master degree. French English. " * 3,
                           "Python engineer with 3 years experience. French required. " * 2)
    assert 0 <= result.compatibility_score <= 100
    assert 0 <= result.detail_score <= 100
    assert result.detail_breakdown
    assert result.evidence["years_experience"] == 5


def test_details_increase_detail_score():
    basic = main.evaluate("Python developer with experience. " * 5, "Python developer. " * 5)
    detailed = main.evaluate("Python developer with 5 years experience, AWS certified, Master degree. French English. " * 3,
                             "Python role requiring 3 years, AWS certification, Master degree, French. " * 2)
    assert detailed.detail_score > basic.detail_score


def test_coach_unavailable_fails_open(monkeypatch):
    monkeypatch.setattr(main, "LLM_ENABLED", True)
    monkeypatch.setattr(main, "LLM_BASE_URL", "http://127.0.0.1:1")
    monkeypatch.setattr(main, "SLM_ENABLED", False)
    assert main.evaluate("Python developer. " * 8, "Python engineer. " * 5).coach is None


def test_generated_inputs_score_in_bounds():
    from hypothesis import given, settings, strategies as st

    @settings(max_examples=15, deadline=None)
    @given(st.text(max_size=100))
    def check(text):
        result = main.evaluate((text + " ") * 2 + " filler resume content " * 10,
                               "job description filler content Python " * 5)
        assert 0 <= result.compatibility_score <= 100
        assert 0 <= result.detail_score <= 100

    check()
