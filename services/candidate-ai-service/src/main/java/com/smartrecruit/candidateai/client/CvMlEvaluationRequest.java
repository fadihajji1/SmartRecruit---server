package com.smartrecruit.candidateai.client;

import com.fasterxml.jackson.annotation.JsonProperty;

public record CvMlEvaluationRequest(
    @JsonProperty("resume_text") String resumeText,
    @JsonProperty("job_description") String jobDescription,
    @JsonProperty("include_coach") boolean includeCoach
) {
    public CvMlEvaluationRequest(String resumeText, String jobDescription) {
        this(resumeText, jobDescription, true);
    }
}
