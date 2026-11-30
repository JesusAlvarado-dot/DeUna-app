package cr.deuna.api.reviews;

import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.GeneratedValue;
import jakarta.persistence.GenerationType;
import jakarta.persistence.Id;
import jakarta.persistence.Table;
import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "reviews")
public class Review {

  @Id
  @GeneratedValue(strategy = GenerationType.UUID)
  private UUID id;

  @Column(name = "booking_id", nullable = false)
  private UUID bookingId;

  @Column(name = "business_id", nullable = false)
  private UUID businessId;

  @Column(name = "staff_id", nullable = false)
  private UUID staffId;

  @Column(name = "customer_id", nullable = false)
  private UUID customerId;

  @Column(nullable = false)
  private int rating;

  @Column(length = 1000)
  private String comment;

  @Column(name = "created_at", nullable = false)
  private Instant createdAt;

  protected Review() {}

  public Review(
      UUID bookingId,
      UUID businessId,
      UUID staffId,
      UUID customerId,
      int rating,
      String comment,
      Instant now) {
    this.bookingId = bookingId;
    this.businessId = businessId;
    this.staffId = staffId;
    this.customerId = customerId;
    this.rating = rating;
    this.comment = comment == null || comment.isBlank() ? null : comment.trim();
    this.createdAt = now;
  }

  public UUID getId() {
    return id;
  }

  public UUID getBookingId() {
    return bookingId;
  }

  public int getRating() {
    return rating;
  }
}
