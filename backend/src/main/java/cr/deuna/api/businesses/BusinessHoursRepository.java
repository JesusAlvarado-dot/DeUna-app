package cr.deuna.api.businesses;

import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

public interface BusinessHoursRepository extends JpaRepository<BusinessHours, UUID> {

  List<BusinessHours> findByBusinessIdOrderByDayOfWeekAsc(UUID businessId);

  Optional<BusinessHours> findByBusinessIdAndDayOfWeek(UUID businessId, int dayOfWeek);

  @Modifying(flushAutomatically = true)
  @Query("delete from BusinessHours h where h.businessId = :businessId")
  void deleteAllForBusiness(UUID businessId);
}
