import 'package:flutter/material.dart';

import '../format/formatters.dart';

/// Portada de un establecimiento.
///
/// Mientras no exista el almacenamiento de imágenes, los negocios no tienen fotos reales:
/// se dibuja una portada con el color propio del negocio (`accentHue`) y su monograma.
/// Cuando haya fotos, este widget mostrará `imageUrl` y dejará el diseño como respaldo.
class BusinessCover extends StatelessWidget {
  const BusinessCover({
    super.key,
    required this.name,
    required this.accentHue,
    this.caption,
    this.imageUrl,
    this.compact = false,
    this.showMonogram = true,
    this.icon = Icons.content_cut_rounded,
  });

  final String name;
  final int accentHue;
  final String? caption;
  final String? imageUrl;
  final bool compact;
  final bool showMonogram;

  /// Ícono de fondo: el de la categoría (tijeras, mano…).
  final IconData icon;

  static Color accent(int hue, {double lightness = 0.42}) =>
      HSLColor.fromAHSL(1, hue.toDouble() % 360, 0.55, lightness).toColor();

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    if (url != null) {
      return Image.network(url, fit: BoxFit.cover, errorBuilder: (_, _, _) => _art(context));
    }
    return _art(context);
  }

  Widget _art(BuildContext context) {
    final base = accent(accentHue);
    final deep = accent(accentHue + 18, lightness: 0.24);
    final text = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [base, deep],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned(
            right: -24,
            bottom: -30,
            child: Icon(
              icon,
              size: compact ? 110 : 180,
              color: Colors.white.withValues(alpha: 0.10),
            ),
          ),
          if (showMonogram)
            Positioned(
              left: compact ? 14 : 20,
              top: compact ? 12 : 18,
              child: Text(
                initials(name),
                style: (compact ? text.headlineSmall : text.displaySmall)?.copyWith(
                  color: Colors.white.withValues(alpha: 0.92),
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          if (caption != null)
            Positioned(
              left: 16,
              bottom: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(caption!, style: text.labelSmall?.copyWith(color: Colors.white)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Avatar con iniciales para el equipo y los clientes.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.name, this.hue = 12, this.radius = 24});

  final String name;
  final int hue;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return CircleAvatar(
      radius: radius,
      backgroundColor: BusinessCover.accent(hue, lightness: 0.9),
      child: Text(
        initials(name),
        style: TextStyle(
          fontWeight: FontWeight.w800,
          fontSize: radius * 0.7,
          color: BusinessCover.accent(hue, lightness: 0.28),
        ),
      ),
    );
  }
}
