package cr.deuna.api.scheduling;

import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * Calcula los espacios reservables de un día. Lógica pura, sin base de datos.
 *
 * <p>Un espacio empieza cada {@code stepMinutes} desde la apertura, dura lo que dura el servicio
 * y debe terminar antes del cierre. Está disponible si al menos un barbero no tiene nada que se
 * cruce y si empieza después de {@code earliestStart} (ahora + anticipación mínima).
 */
public final class SlotCalculator {

  private SlotCalculator() {}

  public record OpeningWindow(int openMinute, int closeMinute) {}

  public record Interval(Instant start, Instant end) {
    boolean overlaps(Instant otherStart, Instant otherEnd) {
      return start.isBefore(otherEnd) && end.isAfter(otherStart);
    }
  }

  public record Slot(Instant startsAt, Instant endsAt, List<UUID> freeStaffIds) {}

  public static List<Slot> compute(
      LocalDate date,
      ZoneId zone,
      OpeningWindow window,
      int durationMinutes,
      int stepMinutes,
      List<UUID> staffIds,
      Map<UUID, List<Interval>> busyByStaff,
      Instant earliestStart) {
    if (window == null || staffIds.isEmpty() || durationMinutes <= 0 || stepMinutes <= 0) {
      return List.of();
    }
    Instant dayStart = date.atStartOfDay(zone).toInstant();
    Duration duration = Duration.ofMinutes(durationMinutes);
    List<Slot> slots = new ArrayList<>();

    for (int minute = window.openMinute();
        minute + durationMinutes <= window.closeMinute();
        minute += stepMinutes) {
      Instant start = dayStart.plus(Duration.ofMinutes(minute));
      if (start.isBefore(earliestStart)) {
        continue;
      }
      Instant end = start.plus(duration);
      List<UUID> free = new ArrayList<>();
      for (UUID staffId : staffIds) {
        List<Interval> busy = busyByStaff.getOrDefault(staffId, List.of());
        if (busy.stream().noneMatch(interval -> interval.overlaps(start, end))) {
          free.add(staffId);
        }
      }
      if (!free.isEmpty()) {
        slots.add(new Slot(start, end, List.copyOf(free)));
      }
    }
    return slots;
  }
}
