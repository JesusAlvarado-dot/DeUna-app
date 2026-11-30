package cr.deuna.api.bookings;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import cr.deuna.api.config.TimeConfig;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/**
 * Recordatorios contra las ausencias: uno el día anterior (dentro de las 24 h previas) y otro
 * 2 h antes, solo para citas confirmadas. Cada uno se manda una vez. Las citas reservadas a
 * último momento no reciben el de "mañana".
 */
@Component
public class ReminderJob {

  private static final Logger log = LoggerFactory.getLogger(ReminderJob.class);

  private final BookingRepository bookings;
  private final BookingNotifier notifier;
  private final JdbcClient jdbc;
  private final Clock clock;

  public ReminderJob(
      BookingRepository bookings, BookingNotifier notifier, JdbcClient jdbc, Clock clock) {
    this.bookings = bookings;
    this.notifier = notifier;
    this.jdbc = jdbc;
    this.clock = clock;
  }

  @Scheduled(fixedDelayString = "PT5M", initialDelayString = "PT2M")
  public void run() {
    int sent = sendDue();
    if (sent > 0) {
      log.info("{} recordatorios enviados", sent);
    }
    expireOldWaitlist();
  }

  @Transactional
  public int sendDue() {
    Instant now = clock.instant();
    int sent = 0;
    for (Booking b :
        bookings.findDueDayReminders(
            now.plus(Duration.ofHours(3)), now.plus(Duration.ofHours(24)), now.minus(Duration.ofHours(6)))) {
      notifier.reminder(b, false);
      b.markReminderDaySent(now);
      sent++;
    }
    for (Booking b : bookings.findDueSoonReminders(now, now.plus(Duration.ofHours(2)))) {
      if (b.getCreatedAt().isBefore(b.getStartsAt().minus(Duration.ofHours(3)))) {
        notifier.reminder(b, true);
      }
      b.markReminderSoonSent(now);
      sent++;
    }
    return sent;
  }

  /** Las entradas de lista de espera de días pasados ya no sirven. */
  @Transactional
  public void expireOldWaitlist() {
    LocalDate today = LocalDate.now(clock.withZone(TimeConfig.COSTA_RICA));
    jdbc.sql("UPDATE waitlist_entries SET status = 'EXPIRED' WHERE status = 'ACTIVE' AND day < :today")
        .param("today", today)
        .update();
  }
}
