package cr.deuna.api.auth;

import java.time.Instant;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

interface AuthTokenRepository extends JpaRepository<AuthToken, UUID> {

  Optional<AuthToken> findByTokenHash(String tokenHash);

  /** Al emitir uno nuevo, los anteriores del mismo propósito dejan de servir. */
  @Modifying
  @Query(
      "update AuthToken t set t.usedAt = :now where t.userId = :userId"
          + " and t.purpose = :purpose and t.usedAt is null")
  int invalidateAll(UUID userId, AuthToken.Purpose purpose, Instant now);
}
