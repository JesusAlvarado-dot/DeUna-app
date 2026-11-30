package cr.deuna.api.businesses;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

public interface BusinessRepository extends JpaRepository<Business, UUID> {

  Optional<Business> findFirstByOwnerIdAndDeletedAtIsNullOrderByCreatedAtAsc(UUID ownerId);

  List<Business> findByIdIn(Collection<UUID> ids);

  /** Suma una calificación de forma atómica (sin leer-modificar-escribir en Java). */
  @Modifying
  @Query(
      "update Business b set b.ratingSum = b.ratingSum + :rating,"
          + " b.ratingCount = b.ratingCount + 1 where b.id = :id")
  int addRating(UUID id, int rating);
}
