package cr.deuna.api.businesses;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface ServiceOfferingRepository extends JpaRepository<ServiceOffering, UUID> {

  List<ServiceOffering> findByBusinessIdAndDeletedAtIsNullOrderByPositionAscNameAsc(UUID businessId);

  long countByBusinessIdAndDeletedAtIsNull(UUID businessId);
}
