package cr.deuna.api.reviews;

import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;

public interface ReviewRepository extends JpaRepository<Review, UUID> {

  boolean existsByBookingId(UUID bookingId);

  @Query("select r.bookingId from Review r where r.bookingId in :bookingIds")
  List<UUID> findReviewedBookingIds(Collection<UUID> bookingIds);
}
