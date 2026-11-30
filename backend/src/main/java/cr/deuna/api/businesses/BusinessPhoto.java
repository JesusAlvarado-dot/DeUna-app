package cr.deuna.api.businesses;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.util.UUID;

/**
 * Foto de un establecimiento. {@code url} es nula mientras no exista el servicio de
 * almacenamiento de imágenes (pendiente): la app muestra un marcador con la leyenda.
 */
@Entity
@Table(name = "business_photos")
public class BusinessPhoto {

  @Id
  @GeneratedValue(strategy = GenerationType.UUID)
  private UUID id;

  @Column(name = "business_id", nullable = false)
  private UUID businessId;

  @Column(length = 500)
  private String url;

  @Column(nullable = false, length = 120)
  private String caption;

  @Column(nullable = false)
  private int position;

  @Column(name = "storage_key", length = 300)
  private String storageKey;

  protected BusinessPhoto() {}

  public BusinessPhoto(UUID businessId, String url, String caption, int position) {
    this(businessId, url, caption, position, null);
  }

  public BusinessPhoto(
      UUID businessId, String url, String caption, int position, String storageKey) {
    this.businessId = businessId;
    this.url = url;
    this.caption = caption;
    this.position = position;
    this.storageKey = storageKey;
  }

  public String getStorageKey() {
    return storageKey;
  }

  public UUID getId() {
    return id;
  }

  public UUID getBusinessId() {
    return businessId;
  }

  public String getUrl() {
    return url;
  }

  public String getCaption() {
    return caption;
  }

  public int getPosition() {
    return position;
  }
}
