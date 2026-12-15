package com.smartrecruit.identity;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;

@SpringBootTest(properties = "identity.jwt.secret=local-test-secret-key-at-least-32-characters")
class IdentityServiceApplicationTests {

	@Test
	void contextLoads() {
	}

}
