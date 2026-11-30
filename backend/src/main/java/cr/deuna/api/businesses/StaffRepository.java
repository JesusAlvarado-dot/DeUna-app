package cr.deuna.api.businesses;

import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;

public interface StaffRepository extends JpaRepository<StaffMember, UUID> {

  List<StaffMember> findByBusinessIdAndDeletedAtIsNullOrderByPositionAscDisplayNameAsc(
      UUID businessId);

  long countByBusinessIdAndDeletedAtIsNull(UUID businessId);

  /**
   * Bloquea la fila del barbero hasta el fin de la transacción: serializa las retenciones del
   * mismo barbero para que dos clientes no congelen el mismo espacio a la vez.
   */
  @Lock(LockModeType.PESSIMISTIC_WRITE)
  @Query("select s from StaffMember s where s.id = :id")
  Optional<StaffMember> lockById(UUID id);
}
