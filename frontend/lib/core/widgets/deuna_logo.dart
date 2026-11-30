import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// Logotipo tipográfico: "deuna" + punto coral. El punto es el "¡de una!": decidido, ya.
class DeunaLogo extends StatelessWidget {
  const DeunaLogo({super.key, this.size = 28, this.inverted = false});

  final double size;
  final bool inverted;

  @override
  Widget build(BuildContext context) {
    final color = inverted ? Colors.white : Theme.of(context).colorScheme.onSurface;
    return Semantics(
      label: 'DEUNA',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'deuna',
              style: TextStyle(color: color),
            ),
            const TextSpan(
              text: '.',
              style: TextStyle(color: DeunaColors.coralBright),
            ),
          ],
        ),
        style: TextStyle(
          fontFamily: 'PlusJakartaSans',
          fontSize: size,
          fontWeight: FontWeight.w800,
          letterSpacing: -size * 0.045,
          height: 1,
        ),
      ),
    );
  }
}
