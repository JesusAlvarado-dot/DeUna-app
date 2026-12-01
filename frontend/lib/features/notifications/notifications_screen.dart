import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../core/format/formatters.dart';
import '../../core/models/models.dart';
import '../../core/network/deuna_api.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/common.dart';
import '../auth/application/session_controller.dart';

final notificationsProvider = FutureProvider.autoDispose<List<AppNotification>>(
  (ref) => ref.watch(deunaApiProvider).notifications(),
);

/// Avisos sin leer (la campana). Se refresca al abrir pantallas que la muestran.
final unreadNotificationsProvider = FutureProvider.autoDispose<int>((ref) async {
  if (ref.watch(currentUserProvider) == null) return 0;
  try {
    return await ref.watch(deunaApiProvider).unreadNotifications();
  } catch (_) {
    return 0;
  }
});

class NotificationsBell extends ConsumerWidget {
  const NotificationsBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(currentUserProvider) == null) return const SizedBox.shrink();
    final unread = ref.watch(unreadNotificationsProvider).value ?? 0;
    return IconButton(
      tooltip: unread == 0 ? 'Avisos' : 'Avisos: $unread sin leer',
      onPressed: () => context.push(AppRoutes.notifications),
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 9 ? '9+' : '$unread'),
        child: const Icon(Icons.notifications_none_rounded),
      ),
    );
  }
}

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    // Al abrir la pantalla se marcan como leídos; la lista conserva cuáles eran nuevos.
    Future.microtask(() async {
      await ref.read(notificationsProvider.future).catchError((_) => <AppNotification>[]);
      try {
        await ref.read(deunaApiProvider).markNotificationsRead();
      } catch (_) {}
      ref.invalidate(unreadNotificationsProvider);
    });
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(notificationsProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Avisos')),
      body: items.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(error: e, onRetry: () => ref.invalidate(notificationsProvider)),
        data: (list) => list.isEmpty
            ? const MessageView(
                icon: Icons.notifications_none_rounded,
                title: 'Sin avisos por ahora',
                message:
                    'Aquí te contamos cuando confirmen tu cita, se libere un espacio o se '
                    'acerque tu hora.',
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(notificationsProvider),
                child: ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: DeunaSpace.md),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: DeunaSpace.sm),
                  itemBuilder: (_, i) => ContentWidth(child: _NotificationTile(item: list[i])),
                ),
              ),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.item});

  final AppNotification item;

  IconData get _icon => switch (item.type) {
    'BOOKING_CONFIRMED' => Icons.event_available_rounded,
    'BOOKING_REJECTED' || 'BOOKING_CANCELLED' => Icons.event_busy_rounded,
    'BOOKING_REQUESTED' => Icons.mark_email_unread_outlined,
    'WAITLIST_SLOT' => Icons.bolt_rounded,
    'REMINDER_DAY' || 'REMINDER_SOON' => Icons.alarm_rounded,
    'ATTENDANCE_CONFIRMED' => Icons.how_to_reg_rounded,
    _ => Icons.notifications_none_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final link = item.link;
    return Card(
      color: item.read ? null : scheme.primaryContainer.withValues(alpha: 0.45),
      child: InkWell(
        onTap: link == null ? null : () => context.push(link),
        child: Padding(
          padding: const EdgeInsets.all(DeunaSpace.lg),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(_icon, color: scheme.primary),
              const SizedBox(width: DeunaSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.title, style: text.titleSmall),
                    const SizedBox(height: 2),
                    Text(item.body, style: text.bodyMedium),
                    const SizedBox(height: 4),
                    Text(
                      '${formatRelativeDay(item.createdAt)}, ${formatTime(item.createdAt)}',
                      style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              if (link != null) const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
