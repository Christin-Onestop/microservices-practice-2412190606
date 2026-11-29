package com.zjgsu.tyt.user.config;

import java.util.Map;

import org.springframework.boot.actuate.info.Info;
import org.springframework.boot.actuate.info.InfoContributor;
import org.springframework.core.env.Environment;
import org.springframework.stereotype.Component;

@Component
public class CampusRunnerConfigInfoContributor implements InfoContributor {

    private final Environment environment;

    public CampusRunnerConfigInfoContributor(Environment environment) {
        this.environment = environment;
    }

    @Override
    public void contribute(Info.Builder builder) {
        builder.withDetail("campusrunnerConfig", Map.of(
            "source", environment.getProperty(
                "campusrunner.config.source", "not-loaded"),
            "revision", environment.getProperty(
                "campusrunner.config.revision", "not-loaded"),
            "maintenanceMode", environment.getProperty(
                "campusrunner.config.maintenance-mode",
                Boolean.class,
                false)
        ));
    }
}
