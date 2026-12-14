package com.smartrecruit.candidateai.service;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Primary;
import org.springframework.stereotype.Component;

import com.smartrecruit.candidateai.client.CvMlEvaluationClient;
import com.smartrecruit.candidateai.client.CvMlEvaluationRequest;
import com.smartrecruit.candidateai.client.CvMlEvaluationResponse;

@Component
@Primary
public class MachineLearningResumeAnalysisProvider implements ResumeAnalysisProvider {
    private static final Logger log = LoggerFactory.getLogger(MachineLearningResumeAnalysisProvider.class);

    private final CvMlEvaluationClient client;
    private final HeuristicResumeAnalysisProvider fallback;
    private final String apiKey;

    public MachineLearningResumeAnalysisProvider(
            CvMlEvaluationClient client,
            HeuristicResumeAnalysisProvider fallback,
            @Value("${candidate-ai.ml.api-key:}") String apiKey) {
        this.client = client;
        this.fallback = fallback;
        this.apiKey = apiKey;
    }

    @Override
    public String providerName() {
        return "tfidf-ml-with-heuristic-fallback";
    }

    @Override
    public ResumeAnalysis analyze(String resumeText, String jobDescription) {
        // The ML similarity model needs a target job description. Preserve the
        // existing general-purpose heuristic scan when the request has none.
        if (jobDescription == null || jobDescription.isBlank()) {
            return fallback.analyze(resumeText, jobDescription);
        }
        try {
            CvMlEvaluationResponse result = client.evaluate(
                new CvMlEvaluationRequest(resumeText, jobDescription),
                apiKey.isBlank() ? null : apiKey
            );

            List<String> suggestions = new ArrayList<>();
            if (result.strengths() != null) suggestions.addAll(result.strengths());
            if (result.improvementAreas() != null) suggestions.addAll(result.improvementAreas());
            if (result.explanation() != null && !result.explanation().isBlank()) suggestions.add(result.explanation());

            return new ResumeAnalysis(
                BigDecimal.valueOf(result.compatibilityScore() == null ? 0 : result.compatibilityScore()),
                result.detectedSkills() == null ? List.of() : result.detectedSkills(),
                result.matchedSkills() == null ? List.of() : result.matchedSkills(),
                result.missingSkills() == null ? List.of() : result.missingSkills(),
                suggestions
            );
        } catch (Exception ex) {
            log.warn("CV ML service unavailable; using existing heuristic provider: {}", ex.getMessage());
            return fallback.analyze(resumeText, jobDescription);
        }
    }
}
