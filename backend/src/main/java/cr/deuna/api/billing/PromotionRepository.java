package cr.deuna.api.billing;

import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;

public interface PromotionRepository extends JpaRepository<Promotion, UUID> {

  List<Promotion> findAllByOrderByStartsOnDesc();

  /** Bloquea la promoción: dos citas completadas a la vez no pueden pasarse del presupuesto. */
  @Lock(LockModeType.PESSIMISTIC_WRITE)
  @Query("select p from Promotion p where p.id = :id")
  Optional<Promotion> lockById(UUID id);
}
