package cr.deuna.api.reviews;

import cr.deuna.api.bookings.Booking;
import cr.deuna.api.bookings.BookingRepository;
import cr.deuna.api.bookings.BookingStatus;
import cr.deuna.api.businesses.BusinessRepository;
import cr.deuna.api.shared.ApiException;
import java.time.Clock;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Reseñas verificadas: solo el cliente de una reserva completada puede reseñarla, una vez. */
@Service
public class ReviewService {

  private static final Logger log = LoggerFactory.getLogger(ReviewService.class);

  private final ReviewRepository reviews;
  private final BookingRepository bookings;
  private final BusinessRepository businesses;
  private final Clock clock;

  public ReviewService(
      ReviewRepository reviews,
      BookingRepository bookings,
      BusinessRepository businesses,
      Clock clock) {
    this.reviews = reviews;
    this.bookings = bookings;
    this.businesses = businesses;
    this.clock = clock;
  }

  @Transactional
  public Review create(UUID customerId, UUID bookingId, int rating, String comment) {
    Booking booking =
        bookings.findById(bookingId).orElseThrow(() -> ApiException.notFound("La reserva"));
    if (!booking.getCustomerId().equals(customerId)) {
      log.warn("Acceso denegado: usuario {} intentó reseñar la reserva {}", customerId, bookingId);
      throw ApiException.forbidden();
    }
    if (booking.getStatus() != BookingStatus.COMPLETED) {
      throw ApiException.conflict(
          "NOT_COMPLETED", "Solo podés reseñar una cita que el negocio marcó como completada.");
    }
    if (reviews.existsByBookingId(bookingId)) {
      throw ApiException.conflict("ALREADY_REVIEWED", "Ya reseñaste esta cita.");
    }
    Review review =
        reviews.saveAndFlush(
            new Review(
                bookingId,
                booking.getBusinessId(),
                booking.getStaffId(),
                customerId,
                rating,
                comment,
                clock.instant()));
    businesses.addRating(booking.getBusinessId(), rating);
    return review;
  }
}
