package com.smartrecruit.candidateai.client;

import com.fasterxml.jackson.annotation.JsonIgnoreProperties;
import com.fasterxml.jackson.annotation.JsonProperty;
import java.util.ArrayList;
import java.util.List;
import tools.jackson.core.JsonParser;
import tools.jackson.databind.DeserializationContext;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.annotation.JsonDeserialize;
import tools.jackson.databind.deser.std.StdDeserializer;

@JsonIgnoreProperties(ignoreUnknown = true)
public record CvMlEvaluationResponse(
    @JsonProperty("model_name") String modelName,
    @JsonProperty("model_type") String modelType,
    @JsonProperty("compatibility_score") Integer compatibilityScore,
    @JsonProperty("text_similarity_score") Integer textSimilarityScore,
    @JsonProperty("skill_coverage_score") Integer skillCoverageScore,
    @JsonProperty("detail_score") Integer detailScore,
    @JsonProperty("detail_breakdown") java.util.Map<String, Object> detailBreakdown,
    @JsonProperty("evidence") java.util.Map<String, Object> evidence,
    @JsonProperty("detected_skills") @JsonDeserialize(using = DetectedSkillsDeserializer.class) List<String> detectedSkills,
    @JsonProperty("matched_skills") List<String> matchedSkills,
    @JsonProperty("missing_skills") List<String> missingSkills,
    List<String> strengths,
    @JsonProperty("improvement_areas") List<String> improvementAreas,
    String explanation,
    List<String> limitations,
    @JsonProperty("scoring_mode") String scoringMode,
    @JsonProperty("semantic_model") String semanticModel,
    @JsonProperty("coach") Coach coach
) {
    @JsonIgnoreProperties(ignoreUnknown = true)
    public record Coach(String summary, List<String> strengths, List<String> gaps,
            @JsonProperty("suggested_edits") List<String> suggestedEdits) {}

    /** Accepts both the legacy string list and the ML service's structured skill objects. */
    public static final class DetectedSkillsDeserializer extends StdDeserializer<List<String>> {
        public DetectedSkillsDeserializer() {
            super(List.class);
        }

        @Override
        public List<String> deserialize(JsonParser parser, DeserializationContext context) {
            JsonNode node = parser.readValueAsTree();
            List<String> skills = new ArrayList<>();
            if (node.isArray()) {
                node.forEach(skill -> addSkill(skill, skills));
            } else {
                addSkill(node, skills);
            }
            return skills;
        }

        private static void addSkill(JsonNode skill, List<String> output) {
            String name = skill.isTextual() ? skill.asText() : skill.path("canonical_skill").asText(null);
            if ((name == null || name.isBlank()) && skill.isObject()) {
                name = skill.path("matched_phrase").asText(null);
            }
            if (name != null && !name.isBlank()) output.add(name);
        }
    }
}
