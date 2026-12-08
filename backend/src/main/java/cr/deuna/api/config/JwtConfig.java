package cr.deuna.api.config;

import com.nimbusds.jose.jwk.source.ImmutableSecret;
import cr.deuna.api.defense.SessionValidator;
import java.nio.charset.StandardCharsets;
import java.security.SecureRandom;
import javax.crypto.SecretKey;
import javax.crypto.spec.SecretKeySpec;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.core.DelegatingOAuth2TokenValidator;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtValidators;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtEncoder;

/**
 * Firma y verificación de los JWT que emite la propia API (HS256).
 *
 * <p>El secreto viene de {@code DEUNA_JWT_SECRET} (mínimo 32 bytes). Solo en demo/pruebas, si
 * falta, se genera uno aleatorio al arrancar: los tokens dejan de servir al reiniciar.
 */
@Configuration
public class JwtConfig {

  private static final Logger log = LoggerFactory.getLogger(JwtConfig.class);
  private static final int MIN_SECRET_BYTES = 32;

  @Bean
  public SecretKey jwtSigningKey(DeunaProperties properties) {
    var security = properties.security();
    String secret = security.jwtSecret();
    byte[] bytes;
    if (secret == null || secret.isBlank()) {
      if (!security.allowEphemeralJwtSecret()) {
        throw new IllegalStateException(
            "Falta DEUNA_JWT_SECRET (mínimo " + MIN_SECRET_BYTES + " caracteres).");
      }
      bytes = new byte[MIN_SECRET_BYTES];
      new SecureRandom().nextBytes(bytes);
      log.warn("Sin DEUNA_JWT_SECRET: se usa un secreto aleatorio (solo demo/pruebas).");
    } else {
      bytes = secret.getBytes(StandardCharsets.UTF_8);
      if (bytes.length < MIN_SECRET_BYTES) {
        throw new IllegalStateException(
            "DEUNA_JWT_SECRET debe tener al menos " + MIN_SECRET_BYTES + " bytes.");
      }
    }
    return new SecretKeySpec(bytes, "HmacSHA256");
  }

  @Bean
  public JwtEncoder jwtEncoder(SecretKey jwtSigningKey) {
    return new NimbusJwtEncoder(new ImmutableSecret<>(jwtSigningKey));
  }

  /**
   * Solo HS256 (un token con {@code alg: none} u otro algoritmo se rechaza), emisor {@code
   * deuna-api}, vigente, y con la sesión todavía abierta ({@link SessionValidator}).
   */
  @Bean
  public JwtDecoder jwtDecoder(SecretKey jwtSigningKey, JdbcClient jdbc) {
    var decoder =
        NimbusJwtDecoder.withSecretKey(jwtSigningKey).macAlgorithm(MacAlgorithm.HS256).build();
    decoder.setJwtValidator(
        new DelegatingOAuth2TokenValidator<>(
            JwtValidators.createDefaultWithIssuer("deuna-api"), new SessionValidator(jdbc)));
    return decoder;
  }
}
