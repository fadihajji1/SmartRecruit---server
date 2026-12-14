package com.smartrecruit.candidateai.client;

import org.springframework.cloud.openfeign.FeignClient;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;

@FeignClient(name = "cvMlEvaluationClient", url = "${candidate-ai.ml.base-url:http://localhost:8000}")
public interface CvMlEvaluationClient {
    @PostMapping("/api/v1/evaluate")
    CvMlEvaluationResponse evaluate(
        @RequestBody CvMlEvaluationRequest request,
        @RequestHeader(value = "X-API-Key", required = false) String apiKey
    );
}
