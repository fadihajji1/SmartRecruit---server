package com.smartrecruit.recruitment.model;

import java.time.Instant;
import java.util.UUID;
import jakarta.persistence.*;

@Entity
@Table(name = "job_post_reactions", uniqueConstraints = @UniqueConstraint(name = "uk_job_post_reaction_job_user", columnNames = {"job_id", "user_id"}))
public class JobPostReaction {
    @Id @GeneratedValue(strategy = GenerationType.UUID) private UUID id;
    @ManyToOne(fetch = FetchType.LAZY, optional = false) @JoinColumn(name = "job_id", nullable = false) private JobOffer job;
    @Column(name = "user_id", nullable = false) private UUID userId;
    @Column(name = "created_at", nullable = false, updatable = false) private Instant createdAt = Instant.now();
    protected JobPostReaction() {}
    public JobPostReaction(JobOffer job, UUID userId) { this.job = job; this.userId = userId; }
}
