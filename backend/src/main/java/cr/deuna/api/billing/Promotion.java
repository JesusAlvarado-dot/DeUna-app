package cr.deuna.api.billing;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.time.LocalDate;
import java.util.UUID;

/**
 * Promoción con subsidio de comisión (p. ej. el lanzamiento con barberías fundadoras). Todos los
 * límites son datos editables por el administrador, no constantes en el código.
 */
@Entity
@Table(name = "promotions")
public class Promotion {

  @Id private UUID id;

  @Column(nullable = false, length = 120)
  private String name;

  @Column(nullable = false)
  private boolean active;

  @Column(name = "starts_on", nullable = false)
  private LocalDate startsOn;

  @Column(name = "ends_on", nullable = false)
  private LocalDate endsOn;

  @Column(name = "max_businesses", nullable = false)
  private int maxBusinesses;

  @Column(name = "max_per_business_month", nullable = false)
  private int maxPerBusinessMonth;

  @Column(name = "max_per_month", nullable = false)
  private int maxPerMonth;

  @Column(name = "max_total", nullable = false)
  private int maxTotal;

  @Column(name = "subsidy_budget_crc", nullable = false)
  private long subsidyBudgetCrc;

  @Column(name = "launch_budget_crc", nullable = false)
  private long launchBudgetCrc;

  @Column(name = "created_at", nullable = false)
  private Instant createdAt;

  @Column(name = "updated_at", nullable = false)
  private Instant updatedAt;

  protected Promotion() {}

  public record Terms(
      String name,
      boolean active,
      LocalDate startsOn,
      LocalDate endsOn,
      int maxBusinesses,
      int maxPerBusinessMonth,
      int maxPerMonth,
      int maxTotal,
      long subsidyBudgetCrc,
      long launchBudgetCrc) {}

  public void update(Terms t, Instant now) {
    if (t.endsOn().isBefore(t.startsOn())) {
      throw new IllegalArgumentException("La fecha final no puede ser antes de la inicial");
    }
    this.name = t.name().trim();
    this.active = t.active();
    this.startsOn = t.startsOn();
    this.endsOn = t.endsOn();
    this.maxBusinesses = t.maxBusinesses();
    this.maxPerBusinessMonth = t.maxPerBusinessMonth();
    this.maxPerMonth = t.maxPerMonth();
    this.maxTotal = t.maxTotal();
    this.subsidyBudgetCrc = t.subsidyBudgetCrc();
    this.launchBudgetCrc = t.launchBudgetCrc();
    this.updatedAt = now;
  }

  public boolean covers(LocalDate day) {
    return active && !day.isBefore(startsOn) && !day.isAfter(endsOn);
  }

  public UUID getId() {
    return id;
  }

  public String getName() {
    return name;
  }

  public boolean isActive() {
    return active;
  }

  public LocalDate getStartsOn() {
    return startsOn;
  }

  public LocalDate getEndsOn() {
    return endsOn;
  }

  public int getMaxBusinesses() {
    return maxBusinesses;
  }

  public int getMaxPerBusinessMonth() {
    return maxPerBusinessMonth;
  }

  public int getMaxPerMonth() {
    return maxPerMonth;
  }

  public int getMaxTotal() {
    return maxTotal;
  }

  public long getSubsidyBudgetCrc() {
    return subsidyBudgetCrc;
  }

  public long getLaunchBudgetCrc() {
    return launchBudgetCrc;
  }
}
