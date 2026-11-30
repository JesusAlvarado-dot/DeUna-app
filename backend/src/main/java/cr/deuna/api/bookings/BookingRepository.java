package cr.deuna.api.bookings;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.UUID;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;

public interface BookingRepository extends JpaRepository<Booking, UUID> {

  /** Reservas que ocupan tiempo de alguno de los barberos dentro de [from, to). */
  @Query(
      "select b from Booking b where b.staffId in :staffIds"
          + " and b.startsAt < :to and b.endsAt > :from"
          + " and (b.status in :occupying"
          + "      or (b.status = cr.deuna.api.bookings.BookingStatus.HELD and b.holdExpiresAt > :now))")
  List<Booking> findOccupying(
      Collection<UUID> staffIds,
      Instant from,
      Instant to,
      Collection<BookingStatus> occupying,
      Instant now);

  /** Vence todas las retenciones cuyo tiempo ya pasó. */
  @Modifying(flushAutomatically = true, clearAutomatically = true)
  @Query(
      "update Booking b set b.status = cr.deuna.api.bookings.BookingStatus.EXPIRED,"
          + " b.holdExpiresAt = null, b.updatedAt = :now"
          + " where b.status = cr.deuna.api.bookings.BookingStatus.HELD"
          + " and b.holdExpiresAt <= :now")
  int expireAllHolds(Instant now);

  /** Vence las retenciones vencidas de un barbero (antes de crear una nueva). */
  @Modifying(flushAutomatically = true, clearAutomatically = true)
  @Query(
      "update Booking b set b.status = cr.deuna.api.bookings.BookingStatus.EXPIRED,"
          + " b.holdExpiresAt = null, b.updatedAt = :now"
          + " where b.status = cr.deuna.api.bookings.BookingStatus.HELD"
          + " and b.holdExpiresAt <= :now and b.staffId = :staffId")
  int expireHoldsForStaff(Instant now, UUID staffId);

  List<Booking> findByCustomerIdAndStatus(UUID customerId, BookingStatus status);

  @Query(
      "select b from Booking b where b.status = cr.deuna.api.bookings.BookingStatus.CONFIRMED"
          + " and b.reminderDaySentAt is null and b.startsAt > :from and b.startsAt <= :to"
          + " and b.createdAt <= :createdBefore")
  List<Booking> findDueDayReminders(Instant from, Instant to, Instant createdBefore);

  @Query(
      "select b from Booking b where b.status = cr.deuna.api.bookings.BookingStatus.CONFIRMED"
          + " and b.reminderSoonSentAt is null and b.startsAt > :from and b.startsAt <= :to")
  List<Booking> findDueSoonReminders(Instant from, Instant to);

  long countByCustomerIdAndStatus(UUID customerId, BookingStatus status);

  List<Booking> findByCustomerIdAndStatusOrderByStartsAtDesc(UUID customerId, BookingStatus status);

  List<Booking> findByCustomerIdAndStatusNotOrderByStartsAtDesc(
      UUID customerId, BookingStatus excluded);

  List<Booking> findByBusinessIdAndStartsAtGreaterThanEqualAndStartsAtLessThanOrderByStartsAtAsc(
      UUID businessId, Instant from, Instant to);

  List<Booking> findByBusinessIdAndStatusAndStartsAtGreaterThanEqualOrderByStartsAtAsc(
      UUID businessId, BookingStatus status, Instant from);

  @Query(
      "select count(b) from Booking b where b.businessId = :businessId and b.status in :statuses"
          + " and b.startsAt >= :from and b.startsAt < :to")
  long countInRange(
      UUID businessId, Collection<BookingStatus> statuses, Instant from, Instant to);

  @Query(
      "select coalesce(sum(b.priceCrc), 0) from Booking b where b.businessId = :businessId"
          + " and b.status = cr.deuna.api.bookings.BookingStatus.COMPLETED"
          + " and b.startsAt >= :from and b.startsAt < :to")
  long completedRevenue(UUID businessId, Instant from, Instant to);
}
