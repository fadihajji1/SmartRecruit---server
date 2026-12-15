package com.smartrecruit.recruitment.dto;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.Size;

@Schema(description = "Fields to update; omitted or null fields are unchanged")
public record UpdateJobRequest(
		@Schema(description = "Updated job title") @Size(max = 250) String title,
		@Schema(description = "Updated offer description") String description,
		@Schema(description = "Updated work location") @Size(max = 250) String location,
		@Schema(description = "Updated contract type") @Size(max = 50) String contractType,
		@Schema(description = "Updated feed post text") @Size(max = 3000) String postText) {
}
