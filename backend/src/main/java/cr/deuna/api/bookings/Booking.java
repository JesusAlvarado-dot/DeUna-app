package cr.deuna.api.bookings;

import cr.deuna.api.shared.ApiException;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Duration;
import java.time.Instant;
import java.util.UUID;

/** Reserva de un cliente con un barbero, para un servicio, en un rango de tiempo. */
@Entity
@Table(name = "bookings")
public class Booking {

  @Id
  @GeneratedValue(strategy = GenerationType.UUID)
  private UUID id;

  @Column(name = "business_id", nullable = false)
  private UUID businessId;

  @Column(name = "staff_id", nullable = false)
  private UUID staffId;

  @Column(name = "service_id", nullable = false)
  private UUID serviceId;

  @Column(name = "customer_id", nullable = false)
  private UUID customerId;

  @Column(name = "service_name", nullable = false, length = 120)
  private String serviceName;

  @Column(name = "staff_name", nullable = false, length = 80)
  private String staffName;

  @Column(name = "price_crc", nullable = false)
  private long priceCrc;

  @Column(name = "duration_minutes", nullable = false)
  private int durationMinutes;

  @Column(name = "starts_at", nullable = false)
  private Instant startsAt;

  @Column(name = "ends_at", nullable = false)
  private Instant endsAt;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 20)
  private BookingStatus status;

  @Column(name = "hold_expires_at")
  private Instant holdExpiresAt;

  @Column(length = 500)
  private String notes;

  @Column(name = "created_at", nullable = false)
  private Instant createdAt;

  @Column(name = "updated_at", nullable = false)
  private Instant updatedAt;

  @Column(name = "completed_at")
  private Instant completedAt;

  @Column(name = "commission_bp")
  private Integer commissionBp;

  @Column(name = "commission_crc")
  private Long commissionCrc;

  @Column(nullable = false)
  private boolean subsidized;

  @Column(name = "subsidy_crc", nullable = false)
  private long subsidyCrc;

  @Column(name = "promotion_id")
  private UUID promotionId;

  @Column(name = "attendance_confirmed_at")
  private Instant attendanceConfirmedAt;

  @Column(name = "reminder_day_sent_at")
  private Instant reminderDaySentAt;

  @Column(name = "reminder_soon_sent_at")
  private Instant reminderSoonSentAt;

  protected Booking() {}

  private Booking(
      UUID businessId,
      UUID staffId,
      UUID serviceId,
      UUID customerId,
      String serviceName,
      String staffName,
      long priceCrc,
      int durationMinutes,
      Instant startsAt,
      BookingStatus status,
      Instant holdExpiresAt,
      Instant now) {
    this.businessId = businessId;
    this.staffId = staffId;
    this.serviceId = serviceId;
    this.customerId = customerId;
    this.serviceName = serviceName;
    this.staffName = staffName;
    this.priceCrc = priceCrc;
    this.durationMinutes = durationMinutes;
    this.startsAt = startsAt;
    this.endsAt = startsAt.plus(Duration.ofMinutes(durationMinutes));
    this.status = status;
    this.holdExpiresAt = holdExpiresAt;
    this.createdAt = now;
    this.updatedAt = now;
  }

  /** Congela un espacio para el cliente durante {@code holdDuration}. */
  public static Booking hold(
      UUID businessId,
      UUID staffId,
      UUID serviceId,
      UUID customerId,
      String serviceName,
      String staffName,
      long priceCrc,
      int durationMinutes,
      Instant startsAt,
      Duration holdDuration,
      Instant now) {
    return new Booking(
        businessId,
        staffId,
        serviceId,
        customerId,
        serviceName,
        staffName,
        priceCrc,
        durationMinutes,
        startsAt,
        BookingStatus.HELD,
        now.plus(holdDuration),
        now);
  }

  /** Para datos de demostración e historial: crea una reserva directamente en un estado. */
  public static Booking withStatus(
      UUID businessId,
      UUID staffId,
      UUID serviceId,
      UUID customerId,
      String serviceName,
      String staffName,
      long priceCrc,
      int durationMinutes,
      Instant startsAt,
      BookingStatus status,
      Instant now) {
    if (status == BookingStatus.HELD) {
      throw new IllegalArgumentException("Use hold() para retenciones");
    }
    Booking booking = new Booking(
        businessId,
        staffId,
        serviceId,
        customerId,
        serviceName,
        staffName,
        priceCrc,
        durationMinutes,
        startsAt,
        status,
        null,
        now);
    if (status == BookingStatus.COMPLETED) {
      booking.completedAt = booking.endsAt;
    }
    return booking;
  }

  public boolean isHoldActive(Instant now) {
    return status == BookingStatus.HELD && holdExpiresAt.isAfter(now);
  }

  /** El cliente confirma su retención: pasa a esperar la aceptación del negocio. */
  public void confirm(String notes, Instant now) {
    if (status != BookingStatus.HELD) {
      throw invalidTransition("confirmar");
    }
    if (!holdExpiresAt.isAfter(now)) {
      expire(now);
      throw ApiException.conflict(
          "HOLD_EXPIRED", "Se acabó el tiempo para confirmar. Elegí el horario de nuevo.");
    }
    this.notes = notes == null || notes.isBlank() ? null : notes.trim();
    this.holdExpiresAt = null;
    transition(BookingStatus.PENDING, now);
  }

  /**
   * El cliente suelta su retención antes de que venza. Queda como EXPIRED (igual que si se
   * hubiera vencido): nunca fue una reserva, así que no aparece en su historial.
   */
  public void release(Instant now) {
    if (status != BookingStatus.HELD) {
      throw invalidTransition("liberar");
    }
    expire(now);
  }

  public void expire(Instant now) {
    this.holdExpiresAt = null;
    transition(BookingStatus.EXPIRED, now);
  }

  public void accept(Instant now) {
    requireStatus(BookingStatus.PENDING, "aceptar");
    transition(BookingStatus.CONFIRMED, now);
  }

  public void reject(Instant now) {
    requireStatus(BookingStatus.PENDING, "rechazar");
    transition(BookingStatus.REJECTED, now);
  }

  public void complete(Instant now) {
    requireStatus(BookingStatus.CONFIRMED, "completar");
    if (now.isBefore(startsAt)) {
      throw ApiException.conflict(
          "TOO_EARLY", "Solo se puede completar una cita que ya empezó.");
    }
    this.completedAt = now;
    transition(BookingStatus.COMPLETED, now);
  }

  /**
   * Fija la comisión de una cita completada (una sola vez). Si está subsidiada, DEUNA cubre la
   * comisión: el negocio recibe el 100 % y {@code subsidyCrc} es lo que pone la promoción.
   */
  public void settleCommission(int basisPoints, long commission, UUID promotionId, boolean covered) {
    if (status != BookingStatus.COMPLETED) {
      throw new IllegalStateException("Solo se liquida una cita completada");
    }
    if (commissionCrc != null) {
      return;
    }
    this.commissionBp = basisPoints;
    this.commissionCrc = commission;
    this.subsidized = covered;
    this.subsidyCrc = covered ? commission : 0;
    this.promotionId = covered ? promotionId : null;
  }

  /** El cliente no llegó. Solo para citas confirmadas que ya empezaron. No genera comisión. */
  public void markNoShow(Instant now) {
    requireStatus(BookingStatus.CONFIRMED, "marcar como ausencia");
    if (now.isBefore(startsAt)) {
      throw ApiException.conflict("TOO_EARLY", "Esperá a la hora de la cita para marcar la ausencia.");
    }
    transition(BookingStatus.NO_SHOW, now);
  }

  /** El cliente confirma que va a llegar (desde el recordatorio). */
  public void confirmAttendance(Instant now) {
    if (status != BookingStatus.CONFIRMED && status != BookingStatus.PENDING) {
      throw invalidTransition("confirmar la asistencia de");
    }
    if (!now.isBefore(startsAt)) {
      throw ApiException.conflict("TOO_LATE", "La cita ya empezó.");
    }
    this.attendanceConfirmedAt = now;
    this.updatedAt = now;
  }

  public void markReminderDaySent(Instant now) {
    this.reminderDaySentAt = now;
  }

  public void markReminderSoonSent(Instant now) {
    this.reminderSoonSentAt = now;
  }

  /** Cancelación de una cita futura (cliente o negocio). */
  public void cancel(Instant now) {
    if (status != BookingStatus.PENDING && status != BookingStatus.CONFIRMED) {
      throw invalidTransition("cancelar");
    }
    if (!now.isBefore(startsAt)) {
      throw ApiException.conflict("TOO_LATE", "La cita ya empezó; no se puede cancelar.");
    }
    transition(BookingStatus.CANCELLED, now);
  }

  public boolean canBeCancelledBy(Instant now) {
    return (status == BookingStatus.PENDING || status == BookingStatus.CONFIRMED)
        && now.isBefore(startsAt);
  }

  private void requireStatus(BookingStatus expected, String action) {
    if (status != expected) {
      throw invalidTransition(action);
    }
  }

  private ApiException invalidTransition(String action) {
    return ApiException.conflict(
        "INVALID_STATUS", "No se puede " + action + " una reserva en estado " + status + ".");
  }

  private void transition(BookingStatus next, Instant now) {
    this.status = next;
    this.updatedAt = now;
  }

  public UUID getId() {
    return id;
  }

  public UUID getBusinessId() {
    return businessId;
  }

  public UUID getStaffId() {
    return staffId;
  }

  public UUID getServiceId() {
    return serviceId;
  }

  public UUID getCustomerId() {
    return customerId;
  }

  public String getServiceName() {
    return serviceName;
  }

  public String getStaffName() {
    return staffName;
  }

  public long getPriceCrc() {
    return priceCrc;
  }

  public int getDurationMinutes() {
    return durationMinutes;
  }

  public Instant getStartsAt() {
    return startsAt;
  }

  public Instant getEndsAt() {
    return endsAt;
  }

  public BookingStatus getStatus() {
    return status;
  }

  public Instant getHoldExpiresAt() {
    return holdExpiresAt;
  }

  public String getNotes() {
    return notes;
  }

  public Instant getCompletedAt() {
    return completedAt;
  }

  public Long getCommissionCrc() {
    return commissionCrc;
  }

  public Integer getCommissionBp() {
    return commissionBp;
  }

  public boolean isSubsidized() {
    return subsidized;
  }

  public long getSubsidyCrc() {
    return subsidyCrc;
  }

  public Instant getAttendanceConfirmedAt() {
    return attendanceConfirmedAt;
  }

  public Instant getReminderDaySentAt() {
    return reminderDaySentAt;
  }

  public Instant getReminderSoonSentAt() {
    return reminderSoonSentAt;
  }

  public Instant getCreatedAt() {
    return createdAt;
  }
}
