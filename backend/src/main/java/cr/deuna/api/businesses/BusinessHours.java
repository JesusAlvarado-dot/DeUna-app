package cr.deuna.api.businesses;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.util.UUID;

/** Horario de un día (ISO, 1 = lunes) en minutos desde la medianoche, hora de Costa Rica. */
@Entity
@Table(name = "business_hours")
public class BusinessHours {

  @Id
  @GeneratedValue(strategy = GenerationType.UUID)
  private UUID id;

  @Column(name = "business_id", nullable = false)
  private UUID businessId;

  @Column(name = "day_of_week", nullable = false)
  private int dayOfWeek;

  @Column(name = "open_minute", nullable = false)
  private int openMinute;

  @Column(name = "close_minute", nullable = false)
  private int closeMinute;

  protected BusinessHours() {}

  public BusinessHours(UUID businessId, int dayOfWeek, int openMinute, int closeMinute) {
    this.businessId = businessId;
    this.dayOfWeek = dayOfWeek;
    this.openMinute = openMinute;
    this.closeMinute = closeMinute;
  }

  public UUID getBusinessId() {
    return businessId;
  }

  public int getDayOfWeek() {
    return dayOfWeek;
  }

  public int getOpenMinute() {
    return openMinute;
  }

  public int getCloseMinute() {
    return closeMinute;
  }
}
