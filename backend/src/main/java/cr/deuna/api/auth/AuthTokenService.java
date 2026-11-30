package cr.deuna.api.auth;

import cr.deuna.api.shared.ApiException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Emite y consume tokens de un solo uso. El token en claro solo existe en el enlace del correo. */
@Service
public class AuthTokenService {

  private static final SecureRandom RANDOM = new SecureRandom();

  private final AuthTokenRepository tokens;
  private final Clock clock;

  public AuthTokenService(AuthTokenRepository tokens, Clock clock) {
    this.tokens = tokens;
    this.clock = clock;
  }

  @Transactional
  public String issue(UUID userId, AuthToken.Purpose purpose, Duration ttl) {
    Instant now = clock.instant();
    tokens.invalidateAll(userId, purpose, now);
    byte[] bytes = new byte[32];
    RANDOM.nextBytes(bytes);
    String raw = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    tokens.save(new AuthToken(userId, purpose, hash(raw), now.plus(ttl), now));
    return raw;
  }

  /** Devuelve el usuario dueño del token y lo marca usado; falla si no sirve. */
  @Transactional
  public UUID consume(String raw, AuthToken.Purpose purpose) {
    Instant now = clock.instant();
    AuthToken token =
        tokens
            .findByTokenHash(hash(raw == null ? "" : raw))
            .filter(t -> t.getPurpose() == purpose && t.isUsable(now))
            .orElseThrow(
                () ->
                    ApiException.badRequest(
                        "INVALID_TOKEN", "El enlace no es válido o ya venció. Pedí uno nuevo."));
    token.markUsed(now);
    return token.getUserId();
  }

  static String hash(String raw) {
    try {
      byte[] digest =
          MessageDigest.getInstance("SHA-256").digest(raw.getBytes(StandardCharsets.UTF_8));
      return HexFormat.of().formatHex(digest);
    } catch (NoSuchAlgorithmException e) {
      throw new IllegalStateException(e);
    }
  }
}
