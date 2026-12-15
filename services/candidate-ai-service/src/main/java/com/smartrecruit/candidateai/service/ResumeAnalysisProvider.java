package com.smartrecruit.candidateai.service;

public interface ResumeAnalysisProvider {
    String providerName();
    ResumeAnalysis analyze(String resumeText, String jobDescription);
    default ResumeAnalysis analyze(String resumeText, String jobDescription, boolean includeCoach) {
        return analyze(resumeText, jobDescription);
    }
}
