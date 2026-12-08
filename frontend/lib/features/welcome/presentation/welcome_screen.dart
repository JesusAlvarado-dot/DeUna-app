import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/deuna_logo.dart';

/// Bienvenida: propuesta de valor y entrada a explorar o iniciar sesión.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Fondo oscuro: hora e íconos del sistema en claro.
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: DeunaColors.ink,
        body: SafeArea(
          child: LayoutBuilder(
            // Ocupa toda la altura en teléfonos; en pantallas bajas se desplaza en vez de desbordarse.
            builder: (context, viewport) => SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: viewport.maxHeight, maxWidth: 480),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const DeunaLogo(size: 34, inverted: true),
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 32),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const _HeroArt(),
                              const SizedBox(height: 36),
                              Text(
                                'Tu cita,\nde una.',
                                style: text.displayMedium?.copyWith(color: Colors.white),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                'Encontrá barberías y salones de uñas cerca, compará precios y '
                                'reseñas reales, elegí a tu barbero o manicurista y reservá en '
                                'segundos.',
                                style: text.bodyLarge?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.72),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FilledButton(
                              onPressed: () => context.go(AppRoutes.explore),
                              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(54)),
                              child: const Text('Buscar cerca de mí'),
                            ),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: () => context.push(AppRoutes.login),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(54),
                                foregroundColor: Colors.white,
                                side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                              ),
                              child: const Text('Iniciar sesión'),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Barberías y uñas hoy · salones, spas y más pronto',
                              textAlign: TextAlign.center,
                              style: text.bodySmall?.copyWith(
                                color: Colors.white.withValues(alpha: 0.5),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              alignment: WrapAlignment.center,
                              children: [
                                for (final (label, path) in [
                                  ('Términos', AppRoutes.terms),
                                  ('Privacidad', AppRoutes.privacy),
                                  ('Legal', AppRoutes.legal),
                                ])
                                  TextButton(
                                    onPressed: () => context.push(path),
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.white.withValues(alpha: 0.75),
                                      minimumSize: const Size(48, 40),
                                      textStyle: text.labelMedium,
                                    ),
                                    child: Text(label),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Composición gráfica: tarjetas de categorías, con barberías y uñas activas.
class _HeroArt extends StatelessWidget {
  const _HeroArt();

  @override
  Widget build(BuildContext context) {
    Widget tile(IconData icon, String label, {bool active = false}) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: active ? DeunaColors.coral : Colors.white.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(DeunaRadius.lg),
          border: Border.all(color: Colors.white.withValues(alpha: active ? 0 : 0.1)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      );
    }

    return ExcludeSemantics(
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          tile(Icons.content_cut_rounded, 'Barberías', active: true),
          tile(Icons.face_retouching_natural, 'Salones'),
          tile(Icons.spa_outlined, 'Spas'),
          tile(Icons.local_car_wash_outlined, 'Lavacar'),
          tile(Icons.back_hand_outlined, 'Uñas', active: true),
        ],
      ),
    );
  }
}
