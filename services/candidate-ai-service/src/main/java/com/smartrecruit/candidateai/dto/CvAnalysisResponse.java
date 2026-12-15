package com.smartrecruit.candidateai.dto;

import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import com.smartrecruit.candidateai.domain.CvAnalysis;
import com.smartrecruit.candidateai.client.CvMlEvaluationResponse;

public record CvAnalysisResponse(UUID id, UUID cvId, String analysisType, String provider, String model,
        Boolean fallbackUsed, Integer textSimilarityScore, Integer skillCoverageScore,
        BigDecimal score, List<String> skills, List<String> matchedKeywords, List<String> missingKeywords,
        List<String> suggestions, String scoringMode, String semanticModel,
        CvMlEvaluationResponse.Coach coach, Instant createdAt) {
    public static CvAnalysisResponse from(CvAnalysis a, List<String> skills, List<String> matched,
            List<String> missing, List<String> suggestions, CvMlEvaluationResponse.Coach coach) {
        return new CvAnalysisResponse(a.getId(), a.getCvId(), a.getAnalysisType(), a.getProvider(), a.getModel(),
            a.isFallbackUsed(), a.getTextSimilarityScore(), a.getSkillCoverageScore(),
            a.getScore(), skills, matched, missing, suggestions, a.getScoringMode(), a.getSemanticModel(), coach, a.getCreatedAt());
    }
}
