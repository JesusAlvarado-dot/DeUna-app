package cr.deuna.api.businesses;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/** Un servicio que ofrece un establecimiento (corte, barba…), con precio en colones. */
@Entity
@Table(name = "services")
public class ServiceOffering {

  @Id
  @GeneratedValue(strategy = GenerationType.UUID)
  private UUID id;

  @Column(name = "business_id", nullable = false)
  private UUID businessId;

  @Column(nullable = false, length = 120)
  private String name;

  @Column(length = 500)
  private String description;

  @Column(name = "duration_minutes", nullable = false)
  private int durationMinutes;

  @Column(name = "price_crc", nullable = false)
  private long priceCrc;

  @Column(nullable = false)
  private boolean active;

  @jakarta.persistence.Enumerated(jakarta.persistence.EnumType.STRING)
  @Column(nullable = false, length = 20)
  private ServiceKind kind = ServiceKind.OTRO;

  @Column(nullable = false)
  private int position;

  @Column(name = "created_at", nullable = false)
  private Instant createdAt;

  @Column(name = "deleted_at")
  private Instant deletedAt;

  protected ServiceOffering() {}

  public ServiceOffering(
      UUID businessId,
      String name,
      String description,
      int durationMinutes,
      long priceCrc,
      int position,
      Instant now) {
    this.businessId = businessId;
    this.position = position;
    this.createdAt = now;
    this.active = true;
    update(name, description, durationMinutes, priceCrc, true);
  }

  public void update(
      String name, String description, int durationMinutes, long priceCrc, boolean active) {
    this.name = name.trim();
    this.description = description == null || description.isBlank() ? null : description.trim();
    this.durationMinutes = durationMinutes;
    this.priceCrc = priceCrc;
    this.active = active;
  }

  public void setKind(ServiceKind kind) {
    this.kind = kind == null ? ServiceKind.OTRO : kind;
  }

  public ServiceKind getKind() {
    return kind;
  }

  public void delete(Instant now) {
    this.deletedAt = now;
    this.active = false;
  }

  public boolean isBookable() {
    return active && deletedAt == null;
  }

  public UUID getId() {
    return id;
  }

  public UUID getBusinessId() {
    return businessId;
  }

  public String getName() {
    return name;
  }

  public String getDescription() {
    return description;
  }

  public int getDurationMinutes() {
    return durationMinutes;
  }

  public long getPriceCrc() {
    return priceCrc;
  }

  public boolean isActive() {
    return active;
  }

  public int getPosition() {
    return position;
  }

  public Instant getDeletedAt() {
    return deletedAt;
  }
}
