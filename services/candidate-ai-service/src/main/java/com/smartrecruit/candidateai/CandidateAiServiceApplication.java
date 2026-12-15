package com.smartrecruit.candidateai;

import io.swagger.v3.oas.annotations.OpenAPIDefinition;
import io.swagger.v3.oas.annotations.info.Info;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.cloud.openfeign.EnableFeignClients;

@OpenAPIDefinition(info = @Info(title = "SmartRecruit Candidate/AI Service API"))
@SpringBootApplication
@EnableFeignClients
public class CandidateAiServiceApplication {
    public static void main(String[] args) {
        SpringApplication.run(CandidateAiServiceApplication.class, args);
    }
}
