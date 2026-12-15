package com.smartrecruit.recruitment.controller;

import java.util.List;
import java.util.UUID;

import org.springdoc.core.annotations.ParameterObject;
import io.swagger.v3.oas.annotations.Parameter;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.http.ResponseEntity;
import org.springframework.http.MediaType;
import org.springframework.core.io.Resource;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;

import com.smartrecruit.recruitment.dto.JobResponse;
import com.smartrecruit.recruitment.service.RecruitmentService;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;

@RestController
@RequestMapping("/api/v1/jobs")
@Tag(name = "Public jobs", description = "Public job search and details")
public class PublicJobController {
	private final RecruitmentService recruitmentService;
	private UUID userId(Jwt jwt) { return UUID.fromString(jwt.getClaimAsString("user_id")); }

	public PublicJobController(RecruitmentService recruitmentService) {
		this.recruitmentService = recruitmentService;
	}

	@GetMapping
	@Operation(summary = "Search published jobs")
	public Page<JobResponse> searchJobs(
			@RequestParam(required = false) String query,
			@Parameter(description = "Alias of query") @RequestParam(required = false) String q,
			@RequestParam(required = false) String location,
			@RequestParam(required = false) String contractType,
			@ParameterObject Pageable pageable,
			@AuthenticationPrincipal Jwt jwt) {
		return recruitmentService.searchPublicJobs(query != null ? query : q, location, contractType, pageable,
				candidateUserId(jwt));
	}

	@GetMapping("/{jobId}")
	@Operation(summary = "Get a published job")
	public ResponseEntity<JobResponse> getJob(@PathVariable UUID jobId, @AuthenticationPrincipal Jwt jwt) {
		return ResponseEntity.ok(recruitmentService.getPublicJob(jobId, candidateUserId(jwt)));
	}

	private UUID candidateUserId(Jwt jwt) {
		if (jwt == null) return null;
		List<String> roles = jwt.getClaimAsStringList("roles");
		return roles != null && roles.contains("CANDIDATE") ? userId(jwt) : null;
	}
	@GetMapping(value = "/{jobId}/image")
	public ResponseEntity<Resource> getImage(@PathVariable UUID jobId) {
		Resource resource = recruitmentService.getPublicJobImage(jobId);
		String filename = resource.getFilename() == null ? "" : resource.getFilename().toLowerCase();
		MediaType type = filename.endsWith(".png") ? MediaType.IMAGE_PNG : filename.endsWith(".webp") ? MediaType.parseMediaType("image/webp") : MediaType.IMAGE_JPEG;
		return ResponseEntity.ok().contentType(type).body(resource);
	}

	@PostMapping("/{jobId}/reaction")
	@PreAuthorize("hasRole('CANDIDATE')")
	public ResponseEntity<java.util.Map<String, Object>> react(@PathVariable UUID jobId, @AuthenticationPrincipal Jwt jwt) {
		return ResponseEntity.ok(recruitmentService.reactToJob(jobId, userId(jwt)));
	}

	@DeleteMapping("/{jobId}/reaction")
	@PreAuthorize("hasRole('CANDIDATE')")
	public ResponseEntity<java.util.Map<String, Object>> unreact(@PathVariable UUID jobId, @AuthenticationPrincipal Jwt jwt) {
		return ResponseEntity.ok(recruitmentService.removeJobReaction(jobId, userId(jwt)));
	}
}
