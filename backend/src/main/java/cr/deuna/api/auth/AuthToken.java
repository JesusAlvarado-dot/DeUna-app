package cr.deuna.api.auth;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/** Token de un solo uso (verificar correo, restablecer contraseña). Solo se guarda su hash. */
@Entity
@Table(name = "auth_tokens")
public class AuthToken {

  public enum Purpose {
    VERIFY_EMAIL,
    RESET_PASSWORD
  }

  @Id
  @GeneratedValue(strategy = GenerationType.UUID)
  private UUID id;

  @Column(name = "user_id", nullable = false)
  private UUID userId;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 20)
  private Purpose purpose;

  @Column(name = "token_hash", nullable = false, length = 64)
  private String tokenHash;

  @Column(name = "expires_at", nullable = false)
  private Instant expiresAt;

  @Column(name = "used_at")
  private Instant usedAt;

  @Column(name = "created_at", nullable = false)
  private Instant createdAt;

  protected AuthToken() {}

  AuthToken(UUID userId, Purpose purpose, String tokenHash, Instant expiresAt, Instant now) {
    this.userId = userId;
    this.purpose = purpose;
    this.tokenHash = tokenHash;
    this.expiresAt = expiresAt;
    this.createdAt = now;
  }

  boolean isUsable(Instant now) {
    return usedAt == null && expiresAt.isAfter(now);
  }

  void markUsed(Instant now) {
    this.usedAt = now;
  }

  UUID getUserId() {
    return userId;
  }

  Purpose getPurpose() {
    return purpose;
  }
}
