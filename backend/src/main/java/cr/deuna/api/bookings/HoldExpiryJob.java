package cr.deuna.api.bookings;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;

/**
 * Libera cada minuto los espacios congelados que nadie confirmó. La disponibilidad ya ignora
 * las retenciones vencidas; esto deja el estado de la tabla al día.
 */
@Component
class HoldExpiryJob {

  private static final Logger log = LoggerFactory.getLogger(HoldExpiryJob.class);

  private final BookingService bookingService;

  HoldExpiryJob(BookingService bookingService) {
    this.bookingService = bookingService;
  }

  @Scheduled(fixedDelayString = "PT1M", initialDelayString = "PT1M")
  void expire() {
    int expired = bookingService.expireStaleHolds();
    if (expired > 0) {
      log.info("{} retenciones vencidas liberadas", expired);
    }
  }
}
