package com.smartrecruit.identity.service;

import java.nio.charset.StandardCharsets;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.core.env.Environment;
import org.springframework.transaction.annotation.Transactional;

import com.smartrecruit.identity.model.PlatformAdministrator;
import com.smartrecruit.identity.model.User;
import com.smartrecruit.identity.repository.UserRepository;

@Component
public class PlatformAdministratorBootstrap implements ApplicationRunner {
	private static final Logger logger = LoggerFactory.getLogger(PlatformAdministratorBootstrap.class);
	private static final String ADMIN_NAME = "Platform Administrator";
	private static final int BCRYPT_MAX_PASSWORD_BYTES = 72;

	private final UserRepository users;
	private final PasswordEncoder passwordEncoder;
	private final String adminEmail;
	private final String adminPassword;
	private final boolean resetPassword;
	private final boolean devProfile;

	public PlatformAdministratorBootstrap(UserRepository users, PasswordEncoder passwordEncoder,
			@Value("${identity.admin.email:}") String adminEmail,
			@Value("${identity.admin.password:}") String adminPassword,
			@Value("${identity.admin.reset-password:false}") boolean resetPassword,
			Environment environment) {
		this.users = users;
		this.passwordEncoder = passwordEncoder;
		this.adminEmail = adminEmail.trim().toLowerCase();
		this.adminPassword = adminPassword;
		this.resetPassword = resetPassword;
		this.devProfile = java.util.Arrays.stream(environment.getActiveProfiles()).anyMatch(p -> p.equalsIgnoreCase("dev"));
	}

	@Override
	@Transactional
	public void run(ApplicationArguments args) {
		if ("admin".equals(adminPassword) && !devProfile) {
			throw new IllegalStateException("Refusing the insecure default administrator password outside the 'dev' profile; set ADMIN_PASSWORD to a private value");
		}
		if (adminPassword.isBlank()) {
			logger.warn("Default platform administrator was not created; configure ADMIN_PASSWORD");
			return;
		}
		if (adminPassword.getBytes(StandardCharsets.UTF_8).length > BCRYPT_MAX_PASSWORD_BYTES) {
			throw new IllegalStateException("ADMIN_PASSWORD must be at most 72 UTF-8 bytes");
		}

		User existingUser = users.findByEmailIgnoreCase(adminEmail).orElse(null);
		if (existingUser != null) {
			if (!(existingUser instanceof PlatformAdministrator)) {
				throw new IllegalStateException(
						"Cannot create default platform administrator; " + adminEmail + " is already in use");
			}
			if (resetPassword) {
				existingUser.setPasswordHash(passwordEncoder.encode(adminPassword));
				existingUser.setStatus(com.smartrecruit.identity.model.AccountStatus.ACTIVE);
				users.save(existingUser);
				logger.info("Reset password of platform administrator {} (ADMIN_RESET_PASSWORD=true)", adminEmail);
			}
			return;
		}

		users.saveAndFlush(new PlatformAdministrator(adminEmail, passwordEncoder.encode(adminPassword), ADMIN_NAME));
		logger.info("Created default platform administrator account: {}", adminEmail);
	}
}
