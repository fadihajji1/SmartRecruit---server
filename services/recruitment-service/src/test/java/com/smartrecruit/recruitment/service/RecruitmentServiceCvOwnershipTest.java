package com.smartrecruit.recruitment.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.UUID;

import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

import com.smartrecruit.recruitment.dto.CreateApplicationRequest;
import com.smartrecruit.recruitment.events.DomainEventPublisher;
import com.smartrecruit.recruitment.repository.ApplicationRepository;
import com.smartrecruit.recruitment.repository.BusinessMemberRepository;
import com.smartrecruit.recruitment.repository.BusinessRepository;
import com.smartrecruit.recruitment.repository.JobOfferRepository;
import com.smartrecruit.recruitment.repository.JobPostReactionRepository;

class RecruitmentServiceCvOwnershipTest {
    @Test
    void rejectsApplicationWhenCvBelongsToAnotherCandidate() {
        BusinessRepository businesses = mock(BusinessRepository.class);
        BusinessMemberRepository members = mock(BusinessMemberRepository.class);
        JobOfferRepository jobs = mock(JobOfferRepository.class);
        ApplicationRepository applications = mock(ApplicationRepository.class);
        JobPostReactionRepository reactions = mock(JobPostReactionRepository.class);
        DomainEventPublisher events = mock(DomainEventPublisher.class);
        CvOwnershipVerifier ownership = mock(CvOwnershipVerifier.class);
        UUID candidateId = UUID.randomUUID();
        UUID cvId = UUID.randomUUID();
        when(ownership.belongsToCandidate(cvId, "candidate-token")).thenReturn(false);
        RecruitmentService service = new RecruitmentService(businesses, members, jobs, applications, reactions, events, ownership);

        ResponseStatusException error = assertThrows(ResponseStatusException.class,
            () -> service.createApplication(candidateId, "Candidate", "candidate@example.com", "candidate-token",
                new CreateApplicationRequest(UUID.randomUUID(), cvId, null)));

        assertEquals(HttpStatus.FORBIDDEN, error.getStatusCode());
        verify(jobs, never()).findByIdAndStatus(org.mockito.ArgumentMatchers.any(), org.mockito.ArgumentMatchers.any());
    }
}
