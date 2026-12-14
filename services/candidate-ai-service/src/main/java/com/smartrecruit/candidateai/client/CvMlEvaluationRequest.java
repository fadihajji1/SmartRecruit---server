package com.smartrecruit.candidateai.client;

import com.fasterxml.jackson.annotation.JsonProperty;

public record CvMlEvaluationRequest(
    @JsonProperty("resume_text") String resumeText,
    @JsonProperty("job_description") String jobDescription
) {}
