package com.smartrecruit.recruitment.service;

import java.util.UUID;

public interface CvOwnershipVerifier {
    boolean belongsToCandidate(UUID cvId, String bearerToken);
}
