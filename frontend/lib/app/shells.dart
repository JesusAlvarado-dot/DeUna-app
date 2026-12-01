import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/theme/tokens.dart';
import '../core/widgets/deuna_logo.dart';

class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

/// Navegación adaptable: barra inferior en teléfono, riel lateral desde 840 px.
class _AdaptiveShell extends StatelessWidget {
  const _AdaptiveShell({required this.shell, required this.destinations, this.railHeader});

  final StatefulNavigationShell shell;
  final List<_Destination> destinations;
  final Widget? railHeader;

  void _go(int index) => shell.goBranch(index, initialLocation: index == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    if (Breakpoints.isWide(context)) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: _go,
              labelType: NavigationRailLabelType.all,
              leading: Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 20),
                child: railHeader ?? const DeunaLogo(size: 22),
              ),
              destinations: [
                for (final d in destinations)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: shell),
          ],
        ),
      );
    }
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: _go,
        destinations: [
          for (final d in destinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
              label: d.label,
            ),
        ],
      ),
    );
  }
}

class CustomerShell extends StatelessWidget {
  const CustomerShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return _AdaptiveShell(
      shell: shell,
      destinations: const [
        _Destination('Explorar', Icons.search_rounded, Icons.search_rounded),
        _Destination('Mapa', Icons.map_outlined, Icons.map_rounded),
        _Destination('Reservas', Icons.event_note_outlined, Icons.event_note_rounded),
        _Destination('Favoritos', Icons.favorite_border_rounded, Icons.favorite_rounded),
        _Destination('Perfil', Icons.person_outline_rounded, Icons.person_rounded),
      ],
    );
  }
}

class AdminShell extends StatelessWidget {
  const AdminShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return _AdaptiveShell(
      shell: shell,
      railHeader: Column(
        children: [
          const DeunaLogo(size: 22),
          const SizedBox(height: 4),
          Text('Admin', style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
      destinations: const [
        _Destination('Resumen', Icons.insights_outlined, Icons.insights_rounded),
        _Destination('Barberías', Icons.storefront_outlined, Icons.storefront_rounded),
        _Destination('Promoción', Icons.local_offer_outlined, Icons.local_offer_rounded),
        _Destination('Actividad', Icons.receipt_long_outlined, Icons.receipt_long_rounded),
        _Destination('Ajustes', Icons.tune_outlined, Icons.tune_rounded),
      ],
    );
  }
}

class OwnerShell extends StatelessWidget {
  const OwnerShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return _AdaptiveShell(
      shell: shell,
      railHeader: Column(
        children: [
          const DeunaLogo(size: 22),
          const SizedBox(height: 4),
          Text('Negocios', style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
      destinations: const [
        _Destination('Inicio', Icons.space_dashboard_outlined, Icons.space_dashboard_rounded),
        _Destination('Agenda', Icons.calendar_month_outlined, Icons.calendar_month_rounded),
        _Destination('Servicios', Icons.content_cut_outlined, Icons.content_cut_rounded),
        _Destination('Equipo', Icons.groups_outlined, Icons.groups_rounded),
        _Destination('Negocio', Icons.storefront_outlined, Icons.storefront_rounded),
      ],
    );
  }
}
