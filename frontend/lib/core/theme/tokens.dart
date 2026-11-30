import 'package:flutter/material.dart';

/// Tokens del sistema de diseño DEUNA.
///
/// Paleta: un rojo-coral cálido ("de una": decidido, rápido) sobre un fondo crema, con un
/// verde azulado de bosque tropical como secundario. Los componentes nunca usan colores
/// fijos: leen `Theme.of(context).colorScheme` o estas constantes semánticas.
abstract final class DeunaColors {
  /// Coral de marca para botones y acciones (contraste AA con blanco: 4,9:1).
  static const coral = Color(0xFFD2361A);

  /// Coral brillante solo para acentos gráficos (punto del logo, pines del mapa).
  static const coralBright = Color(0xFFFF5A36);
  static const coralSoft = Color(0xFFFFE4DC);
  static const onCoralSoft = Color(0xFF5C1608);

  static const forest = Color(0xFF0F766E);
  static const forestSoft = Color(0xFFD5F2EE);
  static const onForestSoft = Color(0xFF073B37);

  static const ink = Color(0xFF16171B);
  static const inkMuted = Color(0xFF5F5B55);
  static const cream = Color(0xFFFAF7F2);
  static const sand = Color(0xFFF2EEE8);
  static const sandDeep = Color(0xFFE6E0D8);
  static const line = Color(0xFFE7E1D8);
  static const lineStrong = Color(0xFFCFC8BE);

  static const star = Color(0xFFF5A524);
  static const amber = Color(0xFFB45309);
  static const amberSoft = Color(0xFFFEF0C7);
  static const danger = Color(0xFFB42318);
  static const dangerSoft = Color(0xFFFEE4E2);
}

abstract final class DeunaSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  /// Margen lateral de página en móvil (diseño desde 360 px).
  static const gutter = 16.0;
}

abstract final class DeunaRadius {
  static const sm = 10.0;
  static const md = 14.0;
  static const lg = 20.0;
  static const xl = 28.0;
}

/// Puntos de quiebre compartidos. Mobile-first: lo base es teléfono.
abstract final class Breakpoints {
  static const tablet = 600.0;
  static const desktop = 840.0;
  static const maxContent = 1100.0;

  static bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= desktop;
}

abstract final class DeunaMotion {
  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 250);
  static const curve = Curves.easeOutCubic;
}
