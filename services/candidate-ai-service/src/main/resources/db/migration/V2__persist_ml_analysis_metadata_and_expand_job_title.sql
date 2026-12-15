ALTER TABLE cv_analysis
    ADD COLUMN fallback_used BOOLEAN,
    ADD COLUMN text_similarity_score INTEGER,
    ADD COLUMN skill_coverage_score INTEGER;

ALTER TABLE job_projection
    ALTER COLUMN title TYPE VARCHAR(250);
