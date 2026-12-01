# syntax=docker/dockerfile:1

FROM eclipse-temurin:25-jdk AS build
WORKDIR /build

# Wrapper, build scripts and the shared lib first so dependency layers cache.
COPY apps/upi/gradlew /build/apps/upi/gradlew
COPY apps/upi/gradle /build/apps/upi/gradle
COPY apps/upi/settings.gradle.kts /build/apps/upi/settings.gradle.kts
COPY apps/upi/build.gradle.kts /build/apps/upi/build.gradle.kts
COPY libs/common /build/libs/common
WORKDIR /build/apps/upi
RUN chmod +x gradlew && ./gradlew --no-daemon dependencies --quiet > /dev/null 2>&1 || true

# Sources change most often — build them last.
COPY apps/upi/src /build/apps/upi/src
RUN ./gradlew --no-daemon bootJar && \
    cp "$(ls build/libs/*.jar | grep -v -- '-plain.jar' | head -n1)" /app.jar

FROM eclipse-temurin:25-jre-alpine
WORKDIR /app
RUN adduser -D -H -u 1001 spring && chown -R spring:spring /app
COPY --from=build --chown=spring:spring /app.jar app.jar
USER spring
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
