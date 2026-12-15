package com.smartrecruit.recruitment.dto;

import java.util.UUID;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

@Schema(description = "Fields required to create a job offer")
public record CreateJobRequest(
		@Schema(description = "Business that owns the offer", requiredMode = Schema.RequiredMode.REQUIRED) @NotNull UUID businessId,
		@Schema(description = "Job title", example = "Java Backend Developer", requiredMode = Schema.RequiredMode.REQUIRED) @NotBlank @Size(max = 250) String title,
		@Schema(description = "Offer description", requiredMode = Schema.RequiredMode.REQUIRED) @NotBlank String description,
		@Schema(description = "Work location", example = "Tunis, Tunisia") @Size(max = 250) String location,
		@Schema(description = "Contract type", example = "FULL_TIME") @Size(max = 50) String contractType,
		@Schema(description = "Short feed post text") @Size(max = 3000) String postText) {
}
