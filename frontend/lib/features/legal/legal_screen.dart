import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/env.dart';
import '../../core/data/providers.dart';
import '../../core/theme/tokens.dart';
import '../../core/widgets/common.dart';
import 'legal_texts.dart';

export 'legal_texts.dart' show LegalDocument;

/// Índice de todo lo legal: documentos, titular y contacto.
class LegalHubScreen extends StatelessWidget {
  const LegalHubScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Legal y privacidad')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
        children: [
          ContentWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: DeunaSpace.md),
                Text('Vigentes desde el $legalUpdatedOn.', style: text.bodySmall),
                const SizedBox(height: DeunaSpace.lg),
                Card(
                  child: Column(
                    children: [
                      for (final (i, doc) in LegalDocument.values.indexed) ...[
                        if (i > 0) const Divider(indent: 16, endIndent: 16),
                        ListTile(
                          leading: Icon(_iconOf(doc)),
                          title: Text(doc.title),
                          subtitle: Text(doc.summary),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => context.push(doc.path),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: DeunaSpace.xl),
                const LegalHolderCard(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static IconData _iconOf(LegalDocument doc) => switch (doc) {
    LegalDocument.terms => Icons.description_outlined,
    LegalDocument.privacy => Icons.privacy_tip_outlined,
    LegalDocument.community => Icons.groups_outlined,
    LegalDocument.business => Icons.storefront_outlined,
    LegalDocument.accountDeletion => Icons.delete_outline_rounded,
  };
}

/// Un documento legal completo.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.document});

  final LegalDocument document;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(document.title)),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: DeunaSpace.xxl),
          children: [
            ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: DeunaSpace.md),
                  Text('Vigente desde el $legalUpdatedOn.', style: text.bodySmall),
                  const SizedBox(height: DeunaSpace.lg),
                  const LegalHolderCard(),
                  for (final (title, body) in document.sections) ...[
                    const SizedBox(height: DeunaSpace.xl),
                    Semantics(header: true, child: Text(title, style: text.titleLarge)),
                    const SizedBox(height: DeunaSpace.sm),
                    _Body(body),
                  ],
                  const SizedBox(height: DeunaSpace.xxl),
                  TextButton.icon(
                    onPressed: () => context.push('/legal'),
                    icon: const Icon(Icons.gavel_rounded),
                    label: const Text('Ver todos los documentos legales'),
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

/// Párrafos separados por línea en blanco; las viñetas ("•") y sub-viñetas ("   –") con sangría.
class _Body extends StatelessWidget {
  const _Body(this.body);

  final String body;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    final paragraphs = body.split('\n\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, paragraph) in paragraphs.indexed) ...[
          if (i > 0) const SizedBox(height: DeunaSpace.md),
          for (final line in paragraph.split('\n'))
            Padding(
              padding: EdgeInsets.only(
                left: line.startsWith('   ')
                    ? 28
                    : line.startsWith('•')
                    ? 8
                    : 0,
                bottom: 4,
              ),
              child: Text(line.trimLeft(), style: style),
            ),
        ],
      ],
    );
  }
}

/// Titular de DEUNA y contacto. Lo que no está configurado en el servidor se muestra como
/// pendiente: nunca se inventan datos legales.
class LegalHolderCard extends ConsumerWidget {
  const LegalHolderCard({super.key});

  static const pending = 'pendiente de publicar';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final legal = ref.watch(appInfoProvider).value?.legal;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    String value(String? v) => (v == null || v.isEmpty) ? pending : v;
    final contact = legal?.contactEmail ?? '';
    final email = contact.isNotEmpty ? contact : Env.supportEmail;

    Widget row(String label, String v) => Padding(
      padding: const EdgeInsets.only(bottom: DeunaSpace.xs),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(
              text: v,
              style: v == pending ? TextStyle(color: scheme.onSurfaceVariant) : null,
            ),
          ],
        ),
        style: text.bodyMedium,
      ),
    );

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(DeunaSpace.lg),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(DeunaRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Titular y contacto', style: text.titleSmall),
          const SizedBox(height: DeunaSpace.sm),
          row('Titular', value(legal?.holderName)),
          row('Cédula', value(legal?.holderId)),
          row('Domicilio', value(legal?.address)),
          row('Correo', email),
        ],
      ),
    );
  }
}
