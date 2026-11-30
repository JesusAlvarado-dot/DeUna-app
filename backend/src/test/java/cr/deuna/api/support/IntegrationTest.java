package cr.deuna.api.support;

import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.test.context.ActiveProfiles;

/**
 * Prueba de integración: contexto completo, PostgreSQL 17 embebido y reloj controlable.
 * Todas comparten el mismo contexto (y la misma base) para no arrancar PostgreSQL varias veces.
 */
@Target(ElementType.TYPE)
@Retention(RetentionPolicy.RUNTIME)
@SpringBootTest
@ActiveProfiles("it")
@Import({TestClockConfig.class, Fixtures.class})
public @interface IntegrationTest {}
