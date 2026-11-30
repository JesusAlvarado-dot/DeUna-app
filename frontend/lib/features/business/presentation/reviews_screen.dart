import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/data/providers.dart';
import '../../../core/format/formatters.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/common.dart';
import 'review_tile.dart';

/// Todas las reseñas verificadas de un establecimiento, con el resumen por estrellas.
class ReviewsScreen extends ConsumerWidget {
  const ReviewsScreen({super.key, required this.businessId});

  final String businessId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = ref.watch(businessReviewsProvider(businessId));
    return Scaffold(
      appBar: AppBar(title: const Text('Reseñas')),
      body: page.when(
        loading: () => const LoadingView(),
        error: (e, _) =>
            ErrorView(error: e, onRetry: () => ref.invalidate(businessReviewsProvider(businessId))),
        data: (p) => p.items.isEmpty
            ? const MessageView(
                icon: Icons.rate_review_outlined,
                title: 'Sin reseñas todavía',
                message: 'Solo quien completa una cita puede reseñar, así que todas son reales.',
              )
            : ListView(
                padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
                children: [
                  ContentWidth(child: _Summary(page: p)),
                  const SizedBox(height: DeunaSpace.lg),
                  for (final r in p.items)
                    ContentWidth(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: DeunaSpace.md),
                        child: ReviewTile(review: r),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.page});

  final ReviewPage page;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final total = page.totalElements == 0 ? 1 : page.totalElements;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(DeunaSpace.lg),
        child: Row(
          children: [
            Column(
              children: [
                Text(formatRating(page.average), style: text.displaySmall),
                StarRow(rating: (page.average ?? 0).round()),
                const SizedBox(height: 4),
                Text('${page.totalElements} reseñas', style: text.bodySmall),
              ],
            ),
            const SizedBox(width: DeunaSpace.xl),
            Expanded(
              child: Column(
                children: [
                  for (var star = 5; star >= 1; star--)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          SizedBox(width: 14, child: Text('$star', style: text.labelSmall)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(99),
                              child: LinearProgressIndicator(
                                value: (page.distribution[star] ?? 0) / total,
                                minHeight: 8,
                                color: DeunaColors.star,
                                backgroundColor: scheme.surfaceContainerHigh,
                                semanticsLabel: '$star estrellas',
                                semanticsValue: '${page.distribution[star] ?? 0}',
                              ),
                            ),
                          ),
                        ],
                      ),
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
