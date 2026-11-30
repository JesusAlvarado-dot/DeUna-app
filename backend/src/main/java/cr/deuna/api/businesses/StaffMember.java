package cr.deuna.api.businesses;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

/** Barbero o empleado de un establecimiento. */
@Entity
@Table(name = "staff")
public class StaffMember {

  @Id
  @GeneratedValue(strategy = GenerationType.UUID)
  private UUID id;

  @Column(name = "business_id", nullable = false)
  private UUID businessId;

  @Column(name = "user_id")
  private UUID userId;

  @Column(name = "display_name", nullable = false, length = 80)
  private String displayName;

  @Column(length = 120)
  private String specialty;

  @Column(length = 500)
  private String bio;

  @Column(nullable = false)
  private boolean active;

  @Column(nullable = false)
  private int position;

  @Column(name = "created_at", nullable = false)
  private Instant createdAt;

  @Column(name = "deleted_at")
  private Instant deletedAt;

  protected StaffMember() {}

  public StaffMember(
      UUID businessId, String displayName, String specialty, String bio, int position, Instant now) {
    this.businessId = businessId;
    this.position = position;
    this.createdAt = now;
    update(displayName, specialty, bio, true);
  }

  public void update(String displayName, String specialty, String bio, boolean active) {
    this.displayName = displayName.trim();
    this.specialty = specialty == null || specialty.isBlank() ? null : specialty.trim();
    this.bio = bio == null || bio.isBlank() ? null : bio.trim();
    this.active = active;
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

  public String getDisplayName() {
    return displayName;
  }

  public String getSpecialty() {
    return specialty;
  }

  public String getBio() {
    return bio;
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
