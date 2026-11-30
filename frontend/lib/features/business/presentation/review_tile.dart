import 'package:flutter/material.dart';

import '../../../core/format/formatters.dart';
import '../../../core/models/models.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/business_cover.dart';
import '../../../core/widgets/common.dart';

class ReviewTile extends StatelessWidget {
  const ReviewTile({super.key, required this.review});

  final Review review;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final r = review;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(DeunaSpace.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                InitialsAvatar(name: r.authorName, hue: r.authorName.hashCode % 360, radius: 18),
                const SizedBox(width: DeunaSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.authorName, style: text.titleSmall),
                      Text(
                        formatRelativeDay(r.createdAt),
                        style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                StarRow(rating: r.rating),
              ],
            ),
            if (r.comment != null) ...[
              const SizedBox(height: DeunaSpace.md),
              Text(r.comment!, style: text.bodyMedium),
            ],
            const SizedBox(height: DeunaSpace.md),
            Row(
              children: [
                if (r.verified) ...[
                  Icon(Icons.verified_rounded, size: 16, color: scheme.secondary),
                  const SizedBox(width: 4),
                  Text(
                    'Cita verificada',
                    style: text.labelSmall?.copyWith(color: scheme.secondary),
                  ),
                  const SizedBox(width: 8),
                ],
                Flexible(
                  child: Text(
                    '${r.serviceName} con ${r.staffName}',
                    style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
