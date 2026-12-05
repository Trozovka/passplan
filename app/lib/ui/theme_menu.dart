import 'package:material_ui/material_ui.dart';

import '../store.dart';

/// App-bar button: Day / Dusk / Night / System, one tap away.
class ThemeMenuButton extends StatelessWidget {
  final AppStore store;
  const ThemeMenuButton({super.key, required this.store});

  static const _items = [
    (ThemeChoice.day, 'Day', 'Sunlight on deck', Icons.light_mode_outlined),
    (ThemeChoice.dusk, 'Dusk', 'Office, bridge by day', Icons.contrast),
    (ThemeChoice.night, 'Night', 'Bridge at night', Icons.dark_mode_outlined),
    (
      ThemeChoice.system,
      'System',
      'Follow the device',
      Icons.settings_suggest_outlined,
    ),
  ];

  @override
  Widget build(BuildContext context) => PopupMenuButton<ThemeChoice>(
    tooltip: 'Look: Day, Dusk or Night',
    icon: Icon(
      Icons.contrast,
      color: Theme.of(context).appBarTheme.foregroundColor,
    ),
    onSelected: store.setTheme,
    itemBuilder: (_) => [
      for (final (v, name, what, icon) in _items)
        PopupMenuItem(
          value: v,
          height: 56,
          child: ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(icon),
            title: Text(name),
            subtitle: Text(what),
            trailing: store.themeChoice == v ? const Icon(Icons.check) : null,
          ),
        ),
    ],
  );
}
