# API de DEUNA. Imagen de producción: JRE 21, usuario sin privilegios, sin PostgreSQL embebido.
FROM eclipse-temurin:21-jdk-noble AS build
WORKDIR /src
COPY .mvn .mvn
COPY mvnw pom.xml ./
RUN chmod +x mvnw && ./mvnw -B -q -Pprod dependency:go-offline
COPY src src
# Las pruebas corren en CI (.github/workflows/ci.yml); aquí solo se empaqueta.
RUN ./mvnw -B -q -Pprod -DskipTests package && cp target/deuna-api-*.jar /app.jar

FROM eclipse-temurin:21-jre-noble
RUN useradd --system --uid 10001 --home /app deuna
WORKDIR /app
COPY --from=build /app.jar /app/app.jar
USER deuna
ENV JAVA_TOOL_OPTIONS="-XX:MaxRAMPercentage=70 -XX:+ExitOnOutOfMemoryError"
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "/app/app.jar", "--spring.profiles.active=prod"]
