package cr.deuna.api.defense;

import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.users.User;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.security.GeneralSecurityException;
import java.util.HexFormat;
import java.util.List;
import javax.crypto.Mac;
import javax.crypto.SecretKey;
import org.springframework.stereotype.Component;

/**
 * Credenciales señuelo: parecen reales, no sirven para nada y nadie legítimo las conoce.
 *
 * <p>Aparecen solo en el {@code .env} falso que devuelve la trampa de {@code /.env}. Si alguien
 * después intenta entrar con ese correo o manda esa llave, sabemos que leyó el archivo robado:
 * se registra como crítico y se bloquea su IP, aunque venga de otra conexión.
 *
 * <p>Se derivan del secreto del JWT con HMAC, así que son estables entre reinicios, distintas en
 * cada instalación y no hay que guardarlas en ningún lado.
 */
@Component
public class Honeytokens {

  private final String email;
  private final String password;
  private final String dbPassword;
  private final String apiKey;

  public Honeytokens(SecretKey jwtSigningKey, DeunaProperties properties) {
    String domain = domainOf(properties.appUrl());
    this.email = "soporte.interno." + derive(jwtSigningKey, "email", 6) + "@" + domain;
    this.password = "Dn!" + derive(jwtSigningKey, "password", 14);
    this.dbPassword = derive(jwtSigningKey, "db", 24);
    this.apiKey = "dk_live_" + derive(jwtSigningKey, "api-key", 32);
  }

  public boolean isDecoyEmail(String candidate) {
    return candidate != null && User.normalizeEmail(candidate).equals(email);
  }

  /** ¿El valor contiene alguno de los secretos señuelo? (cabeceras, contraseñas…) */
  public boolean containsDecoySecret(String value) {
    if (value == null || value.isEmpty()) {
      return false;
    }
    return List.of(password, dbPassword, apiKey).stream().anyMatch(value::contains);
  }

  /** El {@code .env} falso: creíble para quien lo roba, inútil para entrar. */
  public String fakeEnv() {
    return """
        # DEUNA - produccion (NO SUBIR AL REPOSITORIO)
        SPRING_PROFILES_ACTIVE=prod
        DB_HOST=10.0.3.12
        DB_PORT=5432
        DB_NAME=deuna
        DB_USER=deuna_admin
        DB_PASSWORD=%s
        ADMIN_EMAIL=%s
        ADMIN_PASSWORD=%s
        INTERNAL_API_KEY=%s
        """
        .formatted(dbPassword, email, password, apiKey);
  }

  String email() {
    return email;
  }

  String password() {
    return password;
  }

  String apiKey() {
    return apiKey;
  }

  private static String domainOf(String appUrl) {
    try {
      String host = URI.create(appUrl).getHost();
      if (host == null || host.equals("localhost") || host.matches("[0-9.:]+")) {
        return "deuna.cr";
      }
      return host.startsWith("www.") ? host.substring(4) : host;
    } catch (RuntimeException e) {
      return "deuna.cr";
    }
  }

  private static String derive(SecretKey key, String purpose, int length) {
    try {
      Mac mac = Mac.getInstance("HmacSHA256");
      mac.init(key);
      byte[] digest = mac.doFinal(("deuna-honeytoken:" + purpose).getBytes(StandardCharsets.UTF_8));
      return HexFormat.of().formatHex(digest).substring(0, length);
    } catch (GeneralSecurityException e) {
      throw new IllegalStateException(e);
    }
  }
}
