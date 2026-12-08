package cr.deuna.api;

import static org.assertj.core.api.Assertions.assertThat;

import cr.deuna.api.support.IntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.simple.JdbcClient;

/**
 * Levanta el contexto completo contra PostgreSQL 17 embebido: corren las migraciones de Flyway
 * y Hibernate valida que las entidades coincidan con el esquema.
 */
@IntegrationTest
class DeunaApiApplicationTests {

  @Autowired JdbcClient jdbc;

  @Test
  void elContextoArrancaYLasMigracionesCorren() {
    Integer commission =
        jdbc.sql("SELECT commission_bp FROM platform_settings WHERE id = 1")
            .query(Integer.class)
            .single();
    assertThat(commission).isEqualTo(800);

    Long categories =
        jdbc.sql("SELECT count(*) FROM categories WHERE active").query(Long.class).single();
    assertThat(categories).isEqualTo(2L); // barberías y uñas
  }
}
