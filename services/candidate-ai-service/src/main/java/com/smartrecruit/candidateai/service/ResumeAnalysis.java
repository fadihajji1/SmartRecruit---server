package com.smartrecruit.candidateai.service;

import java.math.BigDecimal;
import java.util.List;
import com.smartrecruit.candidateai.client.CvMlEvaluationResponse;

public record ResumeAnalysis(BigDecimal score, List<String> skills, List<String> matchedKeywords,
        List<String> missingKeywords, List<String> suggestions, String provider, String model,
        boolean fallbackUsed, Integer textSimilarityScore, Integer skillCoverageScore,
        String scoringMode, String semanticModel, CvMlEvaluationResponse.Coach coach,
        Integer detailScore, java.util.Map<String, Object> detailBreakdown, java.util.Map<String, Object> evidence) {
    public ResumeAnalysis(BigDecimal score, List<String> skills, List<String> matchedKeywords,
            List<String> missingKeywords, List<String> suggestions) {
        this(score, skills, matchedKeywords, missingKeywords, suggestions, "heuristic", "resume-heuristics-v1", false, null, null,
            "heuristic", null, null, null, java.util.Map.of(), java.util.Map.of());
    }
}
