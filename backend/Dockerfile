FROM maven:3.9-eclipse-temurin-21 AS build
WORKDIR /app
COPY pom.xml .
RUN mvn dependency:go-offline -B
COPY src ./src
# Image build skips tests; `mvn verify` (with JaCoCo coverage) runs in CI before publishing images.
RUN mvn package -DskipTests -B

FROM eclipse-temurin:21-jre-alpine
WORKDIR /app

# Create non-root user and group (fixed UID/GID for Kubernetes fsGroup alignment)
RUN addgroup -S -g 10001 spring \
    && adduser -S -u 10001 -G spring spring \
    && mkdir -p /data/documents \
    && chown -R spring:spring /data/documents /app

COPY --from=build --chown=spring:spring /app/target/*.jar app.jar

USER 10001:10001

EXPOSE 8080 8081

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
  CMD ["sh", "-c", "wget -qO- http://127.0.0.1:8081/actuator/health/readiness || exit 1"]

ENTRYPOINT ["java", "-XX:+UseContainerSupport", "-XX:MaxRAMPercentage=75.0", "-jar", "app.jar"]
