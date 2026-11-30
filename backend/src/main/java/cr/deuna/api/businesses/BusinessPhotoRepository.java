package cr.deuna.api.businesses;

import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;

public interface BusinessPhotoRepository extends JpaRepository<BusinessPhoto, UUID> {

  List<BusinessPhoto> findByBusinessIdOrderByPositionAsc(UUID businessId);

  long countByBusinessId(UUID businessId);
}
