ALTER TABLE cv_analysis
    ADD COLUMN scoring_mode VARCHAR(32),
    ADD COLUMN semantic_model VARCHAR(160),
    ADD COLUMN coach_json TEXT;
