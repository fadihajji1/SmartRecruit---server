package com.smartrecruit.recruitment.service;

import java.util.UUID;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import org.springframework.http.HttpStatus;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestClient;
import org.springframework.web.server.ResponseStatusException;

@Component
public class CandidateAiCvOwnershipVerifier implements CvOwnershipVerifier {
    private final RestClient client;

    public CandidateAiCvOwnershipVerifier(@Value("${candidate-ai.base-url:http://localhost:8091}") String baseUrl) {
        this.client = RestClient.create(baseUrl);
    }

    @Override
    public boolean belongsToCandidate(UUID cvId, String bearerToken) {
        try {
            Boolean owned = client.get()
                .uri("/api/v1/candidate/cvs/{cvId}/ownership", cvId)
                .header("Authorization", "Bearer " + bearerToken)
                .retrieve().body(Boolean.class);
            return Boolean.TRUE.equals(owned);
        } catch (RestClientException exception) {
            // Fail closed, but distinguish a verifier outage from an ownership mismatch.
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                    "CV ownership verification is temporarily unavailable", exception);
        }
    }
}
