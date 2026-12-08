package cr.deuna.api.auth;

import cr.deuna.api.config.DeunaProperties;
import cr.deuna.api.users.Role;
import cr.deuna.api.users.User;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import org.springframework.security.oauth2.jose.jws.MacAlgorithm;
import org.springframework.security.oauth2.jwt.JwsHeader;
import org.springframework.security.oauth2.jwt.JwtClaimsSet;
import org.springframework.security.oauth2.jwt.JwtEncoder;
import org.springframework.security.oauth2.jwt.JwtEncoderParameters;
import org.springframework.stereotype.Service;

/**
 * Emite el JWT de sesión: {@code sub} = id del usuario, {@code roles} = [rol], {@code sv} =
 * versión de sesión (ver {@code SessionValidator}). La administración tiene sesiones más cortas.
 */
@Service
public class TokenService {

  private final JwtEncoder encoder;
  private final Duration ttl;
  private final Duration adminTtl;
  private final Clock clock;

  public TokenService(JwtEncoder encoder, DeunaProperties properties, Clock clock) {
    this.encoder = encoder;
    this.ttl = Duration.ofHours(properties.security().jwtTtlHours());
    this.adminTtl = Duration.ofHours(properties.security().adminJwtTtlHours());
    this.clock = clock;
  }

  public record IssuedToken(String value, Instant expiresAt) {}

  public IssuedToken issue(User user) {
    Instant now = clock.instant();
    Instant expiresAt = now.plus(user.getRole() == Role.ADMIN ? adminTtl : ttl);
    var claims =
        JwtClaimsSet.builder()
            .issuer("deuna-api")
            .subject(user.getId().toString())
            .issuedAt(now)
            .expiresAt(expiresAt)
            .claim("roles", List.of(user.getRole().name()))
            .claim("sv", user.getSessionVersion())
            .build();
    var header = JwsHeader.with(MacAlgorithm.HS256).build();
    String token = encoder.encode(JwtEncoderParameters.from(header, claims)).getTokenValue();
    return new IssuedToken(token, expiresAt);
  }
}
