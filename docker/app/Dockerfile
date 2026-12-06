# syntax=docker/dockerfile:1.7

ARG MAVEN_IMAGE=maven:3.9.9-eclipse-temurin-17
ARG RUNTIME_IMAGE=eclipse-temurin:17-jre-jammy

FROM ${MAVEN_IMAGE} AS build

WORKDIR /workspace

COPY app/pom.xml app/mvnw app/mvnw.cmd /workspace/
COPY app/.mvn /workspace/.mvn

RUN chmod +x /workspace/mvnw \
    && /workspace/mvnw --batch-mode --no-transfer-progress dependency:go-offline

COPY app/ /workspace/

RUN /workspace/mvnw --batch-mode --no-transfer-progress verify \
    && set -eux; \
       jar="$(find target -maxdepth 1 -type f -name '*.jar' ! -name '*-plain.jar' ! -name '*.original' | head -n 1)"; \
       test -n "${jar}"; \
       cp "${jar}" /tmp/application.jar

FROM ${RUNTIME_IMAGE}

LABEL org.opencontainers.image.title="Pet Clinic" \
      org.opencontainers.image.description="Spring PetClinic application for the Pet Clinic platform" \
      org.opencontainers.image.source="https://github.com/spring-projects/spring-petclinic"

RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 petclinic \
    && useradd --system --uid 10001 --gid petclinic --home-dir /app --shell /usr/sbin/nologin petclinic \
    && mkdir -p /app \
    && chown 10001:10001 /app

WORKDIR /app

COPY --from=build --chown=10001:10001 /tmp/application.jar /app/application.jar

ENV SPRING_PROFILES_ACTIVE=postgres \
    SERVER_PORT=8080 \
    SERVER_SHUTDOWN=graceful \
    JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=75.0 -Djava.security.egd=file:/dev/urandom"

USER 10001:10001

EXPOSE 8080

HEALTHCHECK --interval=15s --timeout=5s --start-period=60s --retries=10 \
  CMD ["curl", "--fail", "--silent", "--show-error", "http://127.0.0.1:8080/actuator/health"]

ENTRYPOINT ["java", "-jar", "/app/application.jar"]
