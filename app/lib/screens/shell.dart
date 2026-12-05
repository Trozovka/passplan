import 'package:material_ui/material_ui.dart';

import '../services/licence.dart';
import '../store.dart';
import '../ui/layout.dart';
import 'help_screen.dart';
import 'home.dart';
import 'settings_screen.dart';

/// The frame around the app: bottom bar on phones, a rail on tablets,
/// a labelled sidebar on Windows.
class AppShell extends StatefulWidget {
  final AppStore store;
  const AppShell({super.key, required this.store});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int tab = 0;

  static const _dest = [
    (Icons.grid_view_outlined, Icons.grid_view, 'Tools'),
    (Icons.help_outline, Icons.help, 'Help'),
    (Icons.settings_outlined, Icons.settings, 'Settings'),
  ];

  void go(int i) => setState(() => tab = i);

  @override
  Widget build(BuildContext context) {
    final page = switch (tab) {
      0 => HomeScreen(store: widget.store),
      1 => HelpScreen(store: widget.store),
      _ => SettingsScreen(store: widget.store),
    };
    final form = context.form;
    if (form == LbForm.phone) {
      return Scaffold(
        body: page,
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: go,
          destinations: [
            for (final (o, s, l) in _dest)
              NavigationDestination(
                icon: Icon(o),
                selectedIcon: Icon(s),
                label: l,
              ),
          ],
        ),
      );
    }
    final desktop = form == LbForm.desktop;
    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            selectedIndex: tab,
            onDestinationSelected: go,
            extended: desktop,
            minExtendedWidth: 200,
            labelType: desktop
                ? NavigationRailLabelType.none
                : NavigationRailLabelType.all,
            leading: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: desktop
                  ? Text(
                      appName,
                      style: Theme.of(context).textTheme.titleLarge,
                    )
                  : const Icon(Icons.menu_book_outlined, size: 28),
            ),
            destinations: [
              for (final (o, s, l) in _dest)
                NavigationRailDestination(
                  icon: Icon(o),
                  selectedIcon: Icon(s),
                  label: Text(l),
                ),
            ],
          ),
          VerticalDivider(
            width: 1,
            color: Theme.of(context).colorScheme.outline,
          ),
          Expanded(child: page),
        ],
      ),
    );
  }
}
