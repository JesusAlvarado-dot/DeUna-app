package cr.deuna.api.businesses;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.EnumType;
import jakarta.persistence.Enumerated;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "businesses")
public class Business {

  @Id
  @GeneratedValue(strategy = GenerationType.UUID)
  private UUID id;

  @Column(name = "owner_id", nullable = false)
  private UUID ownerId;

  @Column(name = "category_slug", nullable = false, length = 40)
  private String categorySlug;

  @Column(nullable = false, length = 120)
  private String name;

  @Column(length = 2000)
  private String description;

  @Column(length = 30)
  private String phone;

  @Column(nullable = false, length = 250)
  private String address;

  @Column(length = 80)
  private String district;

  @Column(length = 80)
  private String canton;

  @Column(length = 80)
  private String province;

  @Column(nullable = false)
  private double latitude;

  @Column(nullable = false)
  private double longitude;

  @Enumerated(EnumType.STRING)
  @Column(nullable = false, length = 20)
  private BusinessStatus status;

  @Column(name = "rating_sum", nullable = false)
  private int ratingSum;

  @Column(name = "rating_count", nullable = false)
  private int ratingCount;

  @Column(name = "accent_hue", nullable = false)
  private int accentHue;

  @Column(name = "created_at", nullable = false)
  private Instant createdAt;

  @Column(name = "deleted_at")
  private Instant deletedAt;

  protected Business() {}

  public Business(
      UUID ownerId,
      String categorySlug,
      String name,
      String address,
      double latitude,
      double longitude,
      int accentHue,
      Instant now) {
    this.ownerId = ownerId;
    this.categorySlug = categorySlug;
    this.name = name;
    this.address = address;
    this.latitude = latitude;
    this.longitude = longitude;
    this.accentHue = accentHue;
    this.status = BusinessStatus.ACTIVE;
    this.createdAt = now;
  }

  public void updateInfo(
      String name,
      String description,
      String phone,
      String address,
      String district,
      String canton,
      String province,
      double latitude,
      double longitude) {
    this.name = name.trim();
    this.description = blankToNull(description);
    this.phone = blankToNull(phone);
    this.address = address.trim();
    this.district = blankToNull(district);
    this.canton = blankToNull(canton);
    this.province = blankToNull(province);
    this.latitude = latitude;
    this.longitude = longitude;
  }

  /** DEUNA aprueba el negocio: aparece en las búsquedas. */
  public void approve() {
    this.status = BusinessStatus.ACTIVE;
  }

  /** DEUNA suspende el negocio: deja de aparecer y no recibe reservas nuevas. */
  public void suspend() {
    this.status = BusinessStatus.SUSPENDED;
  }

  /** Negocio recién creado por un administrador: queda pendiente hasta aprobarlo. */
  public void markPending() {
    this.status = BusinessStatus.PENDING;
  }

  public boolean isVisible() {
    return deletedAt == null && status == BusinessStatus.ACTIVE;
  }

  public Double ratingAverage() {
    return ratingCount == 0 ? null : Math.round(ratingSum * 10.0 / ratingCount) / 10.0;
  }

  private static String blankToNull(String value) {
    return value == null || value.isBlank() ? null : value.trim();
  }

  public UUID getId() {
    return id;
  }

  public UUID getOwnerId() {
    return ownerId;
  }

  public String getCategorySlug() {
    return categorySlug;
  }

  public String getName() {
    return name;
  }

  public String getDescription() {
    return description;
  }

  public String getPhone() {
    return phone;
  }

  public String getAddress() {
    return address;
  }

  public String getDistrict() {
    return district;
  }

  public String getCanton() {
    return canton;
  }

  public String getProvince() {
    return province;
  }

  public double getLatitude() {
    return latitude;
  }

  public double getLongitude() {
    return longitude;
  }

  public BusinessStatus getStatus() {
    return status;
  }

  public int getRatingSum() {
    return ratingSum;
  }

  public int getRatingCount() {
    return ratingCount;
  }

  public int getAccentHue() {
    return accentHue;
  }

  public Instant getDeletedAt() {
    return deletedAt;
  }
}
