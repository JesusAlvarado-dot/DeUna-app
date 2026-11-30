package cr.deuna.api.config;

import com.zaxxer.hikari.HikariDataSource;
import io.zonky.test.db.postgres.embedded.EmbeddedPostgres;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import javax.sql.DataSource;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/**
 * PostgreSQL 17 embebido para el perfil "demo" y las pruebas de integración.
 *
 * <p>Solo se activa con {@code deuna.embedded-db.enabled=true}. En cualquier otro caso la
 * aplicación usa {@code spring.datasource.*} (PostgreSQL instalado).
 */
@Configuration
@ConditionalOnProperty(name = "deuna.embedded-db.enabled", havingValue = "true")
public class EmbeddedDatabaseConfig {

  private static final Logger log = LoggerFactory.getLogger(EmbeddedDatabaseConfig.class);

  @Bean(destroyMethod = "close")
  public EmbeddedPostgres embeddedPostgres(DeunaProperties properties) throws IOException {
    var config = properties.embeddedDb();
    var builder = EmbeddedPostgres.builder().setServerConfig("timezone", "UTC");
    if (config.port() > 0) {
      builder.setPort(config.port());
    }
    if (config.persistent() && config.dataDir() != null && !config.dataDir().isBlank()) {
      Path dir = Path.of(config.dataDir()).toAbsolutePath();
      Files.createDirectories(dir);
      builder.setDataDirectory(dir).setCleanDataDirectory(false);
      log.info("PostgreSQL embebido con datos persistentes en {}", dir);
    }
    EmbeddedPostgres postgres = builder.start();
    log.info("PostgreSQL embebido escuchando en el puerto {}", postgres.getPort());
    return postgres;
  }

  @Bean(destroyMethod = "close")
  public DataSource dataSource(EmbeddedPostgres postgres) {
    var dataSource = new HikariDataSource();
    dataSource.setJdbcUrl(postgres.getJdbcUrl("postgres", "postgres"));
    dataSource.setUsername("postgres");
    dataSource.setMaximumPoolSize(10);
    dataSource.setPoolName("deuna-embedded");
    return dataSource;
  }
}
