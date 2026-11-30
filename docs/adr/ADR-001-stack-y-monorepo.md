# ADR-001: Stack tecnológico y monorepo

- Estado: Aceptado (2026-11-16)

## Contexto

DEUNA necesita app móvil (Android, iOS) y web con una sola base de código, una API que otros
clientes puedan consumir, y búsquedas geográficas. El entorno de desarrollo tiene Flutter 3.44,
JDK 21 y PostgreSQL 17; no tiene Maven, Gradle ni Docker.

## Decisión

- **Frontend:** Flutter 3.44 / Dart 3.12 con Riverpod (estado), go_router (navegación y deep links)
  y dio (HTTP). Plataformas habilitadas: `android`, `ios`, `web`.
- **Backend:** Spring Boot 4.1.2 sobre Java 21, generado con Spring Initializr y construido con el
  Maven wrapper (`mvnw`), lo que evita instalar Maven. Módulos: Web MVC, Security + OAuth2 Resource
  Server (JWT), Data JPA, Validation, Flyway, Actuator, springdoc-openapi 3.2, hibernate-spatial.
- **Base de datos:** PostgreSQL 17 con PostGIS.
- **Repositorio:** monorepo `frontend/` + `backend/` + `docs/`, con git propio en `D:\DeUna App`.

## Alternativas consideradas

- Gradle en vez de Maven: ambos sirven; Maven con wrapper es lo que Initializr entrega listo y
  el equipo no tiene preferencia declarada.
- Repos separados: más ceremonia para un equipo pequeño; se puede dividir después sin cambiar
  la arquitectura porque la API ya es independiente.
- Lombok: descartado; con Java 21 usamos `record` para DTOs y value objects.

## Consecuencias

- Hay que mantener la compatibilidad entre springdoc y Spring Boot 4 al actualizar.
- El `--empty` de `flutter create` dejó una app mínima; el sistema de diseño se construye en Fase 2.
- Spring Boot no lee `.env`: la configuración local va por variables de entorno (`backend/.env.example`).
