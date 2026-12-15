package com.smartrecruit.recruitment.repository;

import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import com.smartrecruit.recruitment.model.JobPostReaction;

public interface JobPostReactionRepository extends JpaRepository<JobPostReaction, UUID> {
    long countByJob_Id(UUID jobId);
    Optional<JobPostReaction> findByJob_IdAndUserId(UUID jobId, UUID userId);
}
