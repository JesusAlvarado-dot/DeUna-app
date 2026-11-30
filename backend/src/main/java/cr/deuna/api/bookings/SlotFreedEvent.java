package cr.deuna.api.bookings;

import java.util.UUID;

/**
 * Se liberó el espacio de una cita (cancelada o rechazada). Lo escucha la lista de espera,
 * después de confirmada la transacción.
 */
public record SlotFreedEvent(UUID bookingId) {}
