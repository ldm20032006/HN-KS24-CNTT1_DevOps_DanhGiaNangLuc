FROM gradle:8.7-jdk17 AS build
WORKDIR /src
COPY --chown=gradle:gradle . .
RUN sed -i 's/\r$//' gradlew && chmod +x gradlew
RUN ./gradlew --no-daemon bootJar

FROM eclipse-temurin:17-jre-alpine
WORKDIR /app
RUN addgroup -S shoplite && adduser -S shoplite -G shoplite
COPY --from=build --chown=shoplite:shoplite /src/build/libs/*.jar /app/shoplite.jar
USER shoplite
ARG APP_VERSION=dev
ENV APP_VERSION=${APP_VERSION}
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/app/shoplite.jar"]
