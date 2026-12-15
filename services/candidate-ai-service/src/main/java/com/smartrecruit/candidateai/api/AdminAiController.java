package com.smartrecruit.candidateai.api;

import java.util.List;
import java.util.Map;
import java.io.IOException;
import java.io.InputStream;
import com.fasterxml.jackson.annotation.JsonProperty;
import com.smartrecruit.candidateai.client.CvMlEvaluationResponse;
import com.smartrecruit.candidateai.service.ResumeAnalysis;
import com.smartrecruit.candidateai.service.ResumeAnalysisProvider;
import com.smartrecruit.candidateai.service.CandidateAiService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.server.ResponseStatusException;
import org.springframework.validation.annotation.Validated;
import org.springframework.http.HttpStatus;
import org.springframework.web.multipart.MultipartFile;
import org.apache.tika.Tika;

@RestController
@RequestMapping("/api/v1/admin/ai")
@PreAuthorize("hasRole('PLATFORM_ADMINISTRATOR')")
@Validated
public class AdminAiController {
    private static final int MAX_JOB_DESCRIPTION_LENGTH = 20000;
    private final ResumeAnalysisProvider provider;
    private final CandidateAiService candidateAiService;
    private final Tika tika = new Tika();
    public AdminAiController(ResumeAnalysisProvider provider, CandidateAiService candidateAiService) { this.provider = provider; this.candidateAiService = candidateAiService; }

    @PostMapping("/evaluate")
    public AdminAiEvaluationResponse evaluate(@Valid @RequestBody Request request) {
        ResumeAnalysis a = provider.analyze(request.resumeText(), request.jobDescription());
        return response(a, request.resumeText());
    }

    @PostMapping(value = "/evaluate-upload", consumes = "multipart/form-data")
    public AdminAiEvaluationResponse evaluateUpload(@RequestParam("file") MultipartFile file,
            @RequestParam("jobDescription") @NotBlank @Size(max = MAX_JOB_DESCRIPTION_LENGTH) String jobDescription) {
        String filename = file.getOriginalFilename() == null ? "" : file.getOriginalFilename().toLowerCase(java.util.Locale.ROOT);
        if (!(filename.endsWith(".pdf") || filename.endsWith(".doc") || filename.endsWith(".docx"))) {
            throw new ResponseStatusException(HttpStatus.UNSUPPORTED_MEDIA_TYPE, "Upload a PDF, DOC, or DOCX file.");
        }
        try (InputStream input = file.getInputStream()) {
            String resumeText = tika.parseToString(input);
            if (resumeText == null || resumeText.isBlank()) {
                throw new ResponseStatusException(HttpStatus.UNPROCESSABLE_ENTITY, "The file contains no readable text.");
            }
            ResumeAnalysis a = provider.analyze(resumeText, jobDescription);
            return response(a, resumeText);
        } catch (ResponseStatusException e) {
            throw e;
        } catch (IOException | org.apache.tika.exception.TikaException e) {
            throw new ResponseStatusException(HttpStatus.UNPROCESSABLE_ENTITY, "The file could not be read.", e);
        }
    }

    @PostMapping(value = "/match-upload", consumes = "multipart/form-data")
    public java.util.Map<String, Object> matchUpload(@RequestParam("file") MultipartFile file,
            @RequestParam(name = "limit", defaultValue = "10") int limit,
            @RequestParam(name = "deep", defaultValue = "false") boolean deep) {
        String filename = file.getOriginalFilename() == null ? "" : file.getOriginalFilename().toLowerCase(java.util.Locale.ROOT);
        if (!(filename.endsWith(".pdf") || filename.endsWith(".doc") || filename.endsWith(".docx"))) {
            throw new ResponseStatusException(HttpStatus.UNSUPPORTED_MEDIA_TYPE, "Upload a PDF, DOC, or DOCX file.");
        }
        try (InputStream input = file.getInputStream()) {
            String resumeText = tika.parseToString(input);
            if (resumeText == null || resumeText.isBlank()) {
                throw new ResponseStatusException(HttpStatus.UNPROCESSABLE_ENTITY, "The file contains no readable text.");
            }
            return candidateAiService.matchJobsFromText(resumeText, limit, deep);
        } catch (ResponseStatusException e) {
            throw e;
        } catch (IOException | org.apache.tika.exception.TikaException e) {
            throw new ResponseStatusException(HttpStatus.UNPROCESSABLE_ENTITY, "The file could not be read.", e);
        }
    }

    private AdminAiEvaluationResponse response(ResumeAnalysis a, String extractedText) {
        String preview = extractedText == null ? "" : extractedText.replaceAll("\\s+", " ").trim();
        if (preview.length() > 4000) preview = preview.substring(0, 4000) + "...";
        return new AdminAiEvaluationResponse(a.score(), a.score(), a.textSimilarityScore(), a.skillCoverageScore(),
            a.detailScore(), a.detailBreakdown(), a.evidence(), a.matchedKeywords(), a.missingKeywords(), a.skills(),
            a.suggestions(), a.suggestions(), a.coach(), a.scoringMode(), a.semanticModel(), a.provider(), a.model(), a.fallbackUsed(), preview);
    }

    public record Request(@NotBlank @Size(max = 20000) String resumeText,
                          @NotBlank @Size(max = 20000) String jobDescription) {}
    public record AdminAiEvaluationResponse(
        java.math.BigDecimal score, @JsonProperty("compatibilityScore") java.math.BigDecimal compatibilityScore,
        Integer textSimilarityScore, Integer skillCoverageScore, Integer detailScore,
        Map<String, Object> detailBreakdown, Map<String, Object> evidence,
        List<String> matchedSkills, List<String> missingSkills, List<String> detectedSkills,
        List<String> strengths, List<String> improvements, CvMlEvaluationResponse.Coach coach,
        String scoringMode, String semanticModel, String provider, String model, boolean fallbackUsed,
        String extractedText) {}
}
