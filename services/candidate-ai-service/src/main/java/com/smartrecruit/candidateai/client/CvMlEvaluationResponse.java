package com.smartrecruit.candidateai.client;

import java.util.List;
import com.fasterxml.jackson.annotation.JsonProperty;

public record CvMlEvaluationResponse(
    @JsonProperty("model_name") String modelName,
    @JsonProperty("model_type") String modelType,
    @JsonProperty("compatibility_score") Integer compatibilityScore,
    @JsonProperty("text_similarity_score") Integer textSimilarityScore,
    @JsonProperty("skill_coverage_score") Integer skillCoverageScore,
    @JsonProperty("detected_skills") List<String> detectedSkills,
    @JsonProperty("matched_skills") List<String> matchedSkills,
    @JsonProperty("missing_skills") List<String> missingSkills,
    List<String> strengths,
    @JsonProperty("improvement_areas") List<String> improvementAreas,
    String explanation,
    List<String> limitations
) {}
