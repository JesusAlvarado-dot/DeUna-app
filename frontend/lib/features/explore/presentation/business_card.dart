import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/data/providers.dart';
import '../../../core/format/formatters.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/business_cover.dart';
import '../../../core/widgets/common.dart';
import '../../auth/application/session_controller.dart';

/// Tarjeta de un establecimiento en listados (explorar, favoritos, mapa).
class BusinessCard extends ConsumerWidget {
  const BusinessCard({super.key, required this.business});

  final BusinessSummary business;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final b = business;

    return Card(
      child: InkWell(
        onTap: () => context.push(AppRoutes.business(b.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 16 / 8,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  BusinessCover(
                    name: b.name,
                    accentHue: b.accentHue,
                    compact: true,
                    icon: b.terms.icon,
                  ),
                  Positioned(top: 8, right: 8, child: FavoriteButton(businessId: b.id)),
                  if (b.distanceKm != null)
                    Positioned(
                      left: 12,
                      bottom: 10,
                      child: _Tag(icon: Icons.near_me_rounded, label: formatDistance(b.distanceKm)),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          b.name,
                          style: text.titleLarge,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      RatingBadge(average: b.ratingAverage, count: b.ratingCount, dense: true),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    b.area.isEmpty ? b.address : b.area,
                    style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _OpenIndicator(open: b.openNow, closeMinute: b.todayCloseMinute),
                      const Spacer(),
                      if (b.minPriceCrc != null)
                        Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: 'desde ',
                                style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                              TextSpan(text: formatColones(b.minPriceCrc!), style: text.titleSmall),
                            ],
                          ),
                        ),
                    ],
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

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(999)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: DeunaColors.ink),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(color: DeunaColors.ink),
          ),
        ],
      ),
    );
  }
}

class _OpenIndicator extends StatelessWidget {
  const _OpenIndicator({required this.open, required this.closeMinute});

  final bool open;
  final int? closeMinute;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = open ? scheme.secondary : scheme.onSurfaceVariant;
    final label = open
        ? 'Abierto${closeMinute != null ? ' · cierra ${formatMinuteOfDay(closeMinute!)}' : ''}'
        : 'Cerrado ahora';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color)),
      ],
    );
  }
}

/// Corazón de favorito. Sin sesión, invita a iniciarla.
class FavoriteButton extends ConsumerWidget {
  const FavoriteButton({super.key, required this.businessId, this.onLight = false});

  final String businessId;
  final bool onLight;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isFavorite = ref.watch(favoriteIdsProvider).contains(businessId);
    final signedIn = ref.watch(currentUserProvider) != null;
    return IconButton.filled(
      tooltip: isFavorite ? 'Quitar de favoritos' : 'Guardar en favoritos',
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: onLight ? 1 : 0.92),
        foregroundColor: isFavorite ? DeunaColors.coral : DeunaColors.ink,
      ),
      icon: Icon(isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded),
      onPressed: () async {
        if (!signedIn) {
          showSnack(context, 'Iniciá sesión para guardar favoritos.');
          context.push(AppRoutes.login);
          return;
        }
        try {
          await ref.read(favoriteIdsProvider.notifier).toggle(businessId);
        } catch (e) {
          if (context.mounted) showError(context, e);
        }
      },
    );
  }
}
