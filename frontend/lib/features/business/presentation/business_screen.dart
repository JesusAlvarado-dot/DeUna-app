import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/data/providers.dart';
import '../../../core/format/formatters.dart';
import '../../../core/maps/deuna_map.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/business_cover.dart';
import '../../../core/widgets/common.dart';
import '../../explore/presentation/business_card.dart';
import 'review_tile.dart';

/// Perfil del establecimiento.
class BusinessScreen extends ConsumerWidget {
  const BusinessScreen({super.key, required this.businessId});

  final String businessId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(businessDetailProvider(businessId));
    return detail.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(
          error: e,
          onRetry: () => ref.invalidate(businessDetailProvider(businessId)),
        ),
      ),
      data: (b) => _BusinessView(business: b),
    );
  }
}

class _BusinessView extends StatefulWidget {
  const _BusinessView({required this.business});

  final BusinessDetail business;

  @override
  State<_BusinessView> createState() => _BusinessViewState();
}

class _BusinessViewState extends State<_BusinessView> {
  /// La barra superior pasa de la portada (oscura) al fondo crema al hacer scroll:
  /// la hora y los íconos del sistema cambian de claro a oscuro para seguir legibles.
  bool _collapsed = false;

  BusinessDetail get business => widget.business;

  @override
  Widget build(BuildContext context) {
    final b = business;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.tablet;

    final collapseAt = (wide ? 340 : 260) - kToolbarHeight - MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) {
          final collapsed = n.metrics.pixels > collapseAt;
          if (n.depth == 0 && collapsed != _collapsed) setState(() => _collapsed = collapsed);
          return false;
        },
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              systemOverlayStyle: _collapsed
                  ? SystemUiOverlayStyle.dark
                  : SystemUiOverlayStyle.light,
              pinned: true,
              expandedHeight: wide ? 340 : 260,
              backgroundColor: scheme.surface,
              leading: Padding(
                padding: const EdgeInsets.all(6),
                child: IconButton.filled(
                  tooltip: 'Volver',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: DeunaColors.ink,
                  ),
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: () => context.canPop() ? context.pop() : context.go(AppRoutes.explore),
                ),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FavoriteButton(businessId: b.id, onLight: true),
                ),
              ],
              flexibleSpace: FlexibleSpaceBar(background: _Gallery(business: b)),
            ),
            SliverToBoxAdapter(
              child: ContentWidth(
                maxWidth: 820,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: DeunaSpace.xl),
                    Text(b.name, style: text.headlineLarge),
                    const SizedBox(height: DeunaSpace.sm),
                    Wrap(
                      spacing: 14,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => context.push(AppRoutes.reviews(b.id)),
                          child: RatingBadge(average: b.ratingAverage, count: b.ratingCount),
                        ),
                        _OpenNow(open: b.openNow),
                      ],
                    ),
                    const SizedBox(height: DeunaSpace.md),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.place_outlined, size: 18, color: scheme.onSurfaceVariant),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            b.fullAddress,
                            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    if (b.phone != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(Icons.phone_outlined, size: 18, color: scheme.onSurfaceVariant),
                          const SizedBox(width: 6),
                          SelectableText(
                            b.phone!,
                            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ],
                    if (b.description != null) ...[
                      const SizedBox(height: DeunaSpace.lg),
                      Text(b.description!, style: text.bodyLarge),
                    ],
                    const SizedBox(height: DeunaSpace.xxl),
                    const SectionHeader('Servicios y precios'),
                    for (final s in b.services) _ServiceRow(business: b, service: s),
                    const SizedBox(height: DeunaSpace.xxl),
                    SectionHeader(CategoryTerms.cap(b.terms.staffPlural)),
                    _StaffStrip(business: b),
                    const SizedBox(height: DeunaSpace.xxl),
                    SectionHeader(
                      'Reseñas verificadas',
                      trailing: b.ratingCount > 0
                          ? TextButton(
                              onPressed: () => context.push(AppRoutes.reviews(b.id)),
                              child: Text('Ver las ${b.ratingCount}'),
                            )
                          : null,
                    ),
                    if (b.recentReviews.isEmpty)
                      Text(
                        'Todavía no tiene reseñas. Solo quien completa una cita puede reseñar.',
                        style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                      )
                    else
                      for (final r in b.recentReviews)
                        Padding(
                          padding: const EdgeInsets.only(bottom: DeunaSpace.md),
                          child: ReviewTile(review: r),
                        ),
                    const SizedBox(height: DeunaSpace.xxl),
                    const SectionHeader('Horario'),
                    _HoursTable(hours: b.hours),
                    const SizedBox(height: DeunaSpace.xxl),
                    const SectionHeader('Ubicación'),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(DeunaRadius.lg),
                      child: SizedBox(
                        height: 200,
                        child: DeunaMap(
                          centerLatitude: b.latitude,
                          centerLongitude: b.longitude,
                          zoom: 15,
                          interactive: false,
                          pins: [
                            MapPin(
                              id: b.id,
                              latitude: b.latitude,
                              longitude: b.longitude,
                              label: b.name,
                              icon: b.terms.icon,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 120),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _BookBar(business: b),
    );
  }
}

class _Gallery extends StatefulWidget {
  const _Gallery({required this.business});

  final BusinessDetail business;

  @override
  State<_Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<_Gallery> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    final b = widget.business;
    final photos = b.photos.isEmpty
        ? [const Photo(id: 'portada', url: null, caption: 'Portada')]
        : b.photos;
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          itemCount: photos.length,
          onPageChanged: (i) => setState(() => _page = i),
          itemBuilder: (_, i) => BusinessCover(
            name: b.name,
            accentHue: b.accentHue + i * 14,
            showMonogram: false,
            icon: b.terms.icon,
            caption: photos[i].url == null
                ? '${photos[i].caption} · foto pendiente'
                : photos[i].caption,
            imageUrl: photos[i].url,
          ),
        ),
        const Positioned(
          left: 0,
          right: 0,
          top: 0,
          height: 110,
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x66000000), Color(0x00000000)],
                ),
              ),
            ),
          ),
        ),
        if (photos.length > 1)
          Positioned(
            right: 16,
            bottom: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${_page + 1}/${photos.length}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _OpenNow extends StatelessWidget {
  const _OpenNow({required this.open});

  final bool open;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: open ? scheme.secondaryContainer : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        open ? 'Abierto ahora' : 'Cerrado ahora',
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
          color: open ? scheme.onSecondaryContainer : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow({required this.business, required this.service});

  final BusinessDetail business;
  final ServiceItem service;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: DeunaSpace.sm),
      child: Card(
        child: InkWell(
          onTap: () => context.push(AppRoutes.book(business.id, serviceId: service.id)),
          child: Padding(
            padding: const EdgeInsets.all(DeunaSpace.lg),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(service.name, style: text.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        [formatDuration(service.durationMinutes), ?service.description].join(' · '),
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: DeunaSpace.md),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(formatColones(service.priceCrc), style: text.titleMedium),
                    Text('Reservar', style: text.labelMedium?.copyWith(color: scheme.primary)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StaffStrip extends StatelessWidget {
  const _StaffStrip({required this.business});

  final BusinessDetail business;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      height: 172,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: business.staff.length,
        separatorBuilder: (_, _) => const SizedBox(width: DeunaSpace.md),
        itemBuilder: (context, i) {
          final s = business.staff[i];
          return SizedBox(
            width: 150,
            child: Card(
              child: InkWell(
                onTap: () => context.push(AppRoutes.book(business.id, staffId: s.id)),
                child: Padding(
                  padding: const EdgeInsets.all(DeunaSpace.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      InitialsAvatar(name: s.displayName, hue: business.accentHue + i * 40),
                      const SizedBox(height: DeunaSpace.sm),
                      Text(
                        s.displayName,
                        style: text.titleSmall,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        s.specialty ?? CategoryTerms.cap(business.terms.staff),
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Spacer(),
                      RatingBadge(average: s.ratingAverage, count: s.ratingCount, dense: true),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HoursTable extends StatelessWidget {
  const _HoursTable({required this.hours});

  final List<OpeningHours> hours;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final today = todayInCostaRica().weekday;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DeunaSpace.lg, vertical: DeunaSpace.md),
        child: Column(
          children: [
            for (var day = 1; day <= 7; day++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        capitalize(weekdayName(day)),
                        style: day == today ? text.titleSmall : text.bodyMedium,
                      ),
                    ),
                    Builder(
                      builder: (_) {
                        final h = hours.where((h) => h.dayOfWeek == day).firstOrNull;
                        return Text(
                          h == null
                              ? 'Cerrado'
                              : '${formatMinuteOfDay(h.openMinute)} – ${formatMinuteOfDay(h.closeMinute)}',
                          style: (day == today ? text.titleSmall : text.bodyMedium)?.copyWith(
                            color: h == null ? scheme.onSurfaceVariant : null,
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _BookBar extends StatelessWidget {
  const _BookBar({required this.business});

  final BusinessDetail business;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final minPrice = business.services.isEmpty
        ? null
        : business.services.map((s) => s.priceCrc).reduce((a, b) => a < b ? a : b);
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      elevation: 8,
      child: SafeArea(
        top: false,
        child: ContentWidth(
          maxWidth: 820,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: DeunaSpace.md),
            child: Row(
              children: [
                if (minPrice != null)
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Desde', style: text.bodySmall),
                        Text(formatColones(minPrice), style: text.titleLarge),
                      ],
                    ),
                  )
                else
                  const Spacer(),
                FilledButton.icon(
                  onPressed: business.services.isEmpty
                      ? null
                      : () => context.push(AppRoutes.book(business.id)),
                  icon: const Icon(Icons.event_available_rounded),
                  label: const Text('Reservar cita'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
