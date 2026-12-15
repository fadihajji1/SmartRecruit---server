CREATE TABLE job_post_reactions (
    id UUID PRIMARY KEY,
    job_id UUID NOT NULL REFERENCES job_offers(id) ON DELETE CASCADE,
    user_id UUID NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT uk_job_post_reaction_job_user UNIQUE (job_id, user_id)
);
CREATE INDEX idx_job_post_reactions_job ON job_post_reactions(job_id);
