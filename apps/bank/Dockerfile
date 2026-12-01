# syntax=docker/dockerfile:1

FROM eclipse-temurin:25-jdk AS build
WORKDIR /build

# Wrapper, build scripts and the shared lib first so dependency layers cache.
COPY apps/bank/gradlew /build/apps/bank/gradlew
COPY apps/bank/gradle /build/apps/bank/gradle
COPY apps/bank/settings.gradle.kts /build/apps/bank/settings.gradle.kts
COPY apps/bank/build.gradle.kts /build/apps/bank/build.gradle.kts
COPY libs/common /build/libs/common
WORKDIR /build/apps/bank
RUN chmod +x gradlew && ./gradlew --no-daemon dependencies --quiet > /dev/null 2>&1 || true

# Sources change most often — build them last.
COPY apps/bank/src /build/apps/bank/src
RUN ./gradlew --no-daemon bootJar && \
    cp "$(ls build/libs/*.jar | grep -v -- '-plain.jar' | head -n1)" /app.jar

FROM eclipse-temurin:25-jre-alpine
WORKDIR /app
RUN adduser -D -H -u 1001 spring && mkdir -p /app/data/avatars && chown -R spring:spring /app
COPY --from=build --chown=spring:spring /app.jar app.jar
USER spring
EXPOSE 9090
ENTRYPOINT ["java", "-jar", "app.jar"]
