package com.smartrecruit.candidateai.service;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.Collection;
import java.util.List;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Primary;
import org.springframework.stereotype.Component;

import com.smartrecruit.candidateai.client.CvMlEvaluationClient;
import com.smartrecruit.candidateai.client.CvMlEvaluationRequest;
import com.smartrecruit.candidateai.client.CvMlEvaluationResponse;
import feign.FeignException;

@Component
@Primary
public class MachineLearningResumeAnalysisProvider implements ResumeAnalysisProvider {
    private static final Logger log = LoggerFactory.getLogger(MachineLearningResumeAnalysisProvider.class);

    private final CvMlEvaluationClient client;
    private final HeuristicResumeAnalysisProvider fallback;
    private final String apiKey;
    private final boolean enabled;

    public MachineLearningResumeAnalysisProvider(
            CvMlEvaluationClient client,
            HeuristicResumeAnalysisProvider fallback,
            @Value("${candidate-ai.ml.api-key:}") String apiKey,
            @Value("${candidate-ai.ml.enabled:true}") boolean enabled) {
        this.client = client;
        this.fallback = fallback;
        this.apiKey = apiKey;
        this.enabled = enabled;
    }

    @Override
    public String providerName() {
        return "cv-ml-service";
    }

    @Override
    public ResumeAnalysis analyze(String resumeText, String jobDescription) {
        return analyze(resumeText, jobDescription, true);
    }

    @Override
    public ResumeAnalysis analyze(String resumeText, String jobDescription, boolean includeCoach) {
        // The ML similarity model needs a target job description. Preserve the
        // existing general-purpose heuristic scan when the request has none.
        if (!enabled || jobDescription == null || jobDescription.isBlank()) {
            ResumeAnalysis result = fallback.analyze(resumeText, jobDescription);
            return new ResumeAnalysis(result.score(), result.skills(), result.matchedKeywords(), result.missingKeywords(),
                result.suggestions(), "heuristic", "resume-heuristics-v1",
                enabled && (jobDescription == null || jobDescription.isBlank()), null, null, "heuristic", null, null, null, java.util.Map.of(), java.util.Map.of());
        }
        try {
            CvMlEvaluationResponse result = client.evaluate(
                new CvMlEvaluationRequest(resumeText, jobDescription, includeCoach),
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
                suggestions, "cv-ml-service", result.modelName(), false,
                result.textSimilarityScore(), result.skillCoverageScore(),
                result.scoringMode() == null ? "tfidf+skills" : result.scoringMode(), result.semanticModel(), result.coach(),
                result.detailScore(), result.detailBreakdown() == null ? java.util.Map.of() : result.detailBreakdown(),
                result.evidence() == null ? java.util.Map.of() : result.evidence()
            );
        } catch (Exception ex) {
            int status = ex instanceof FeignException feignException ? feignException.status() : -1;
            String contentType = ex instanceof FeignException feignException
                ? feignException.responseHeaders().entrySet().stream()
                    .filter(entry -> "content-type".equalsIgnoreCase(entry.getKey()))
                    .map(java.util.Map.Entry::getValue).flatMap(Collection::stream).findFirst().orElse("unknown")
                : "unknown";
            log.warn("CV ML service call failed; using heuristic fallback (status={}, contentType={}, exceptionType={})",
                status, contentType, ex.getClass().getName(), ex);
            ResumeAnalysis result = fallback.analyze(resumeText, jobDescription);
            return new ResumeAnalysis(result.score(), result.skills(), result.matchedKeywords(), result.missingKeywords(),
                result.suggestions(), "heuristic", "resume-heuristics-v1", true, null, null, "heuristic", null, null, null, java.util.Map.of(), java.util.Map.of());
        }
    }
}
