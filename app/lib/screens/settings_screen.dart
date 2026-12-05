import 'package:material_ui/material_ui.dart';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

import '../main.dart' show appVersion;
import '../services/licence.dart';
import '../services/updates.dart';
import 'premium_sheet.dart';
import '../services/suggest.dart';
import '../store.dart';
import '../ui/components/components.dart';
import '../ui/theme/lb_theme.dart';
import '../ui/theme/tokens.dart';
import '../widgets.dart';

class SettingsScreen extends StatelessWidget {
  final AppStore store;
  const SettingsScreen({super.key, required this.store});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListenableBuilder(
        listenable: Listenable.merge([store, licence]),
        builder: (context, _) {
          final current =
              store.themeChoice ??
              (lbDefaultPalette == LbPalette.day
                  ? ThemeChoice.day
                  : ThemeChoice.dusk);
          const looks = [
            (
              ThemeChoice.day,
              'Day',
              'Sunlight on deck',
              Icons.light_mode_outlined,
            ),
            (ThemeChoice.dusk, 'Dusk', 'Office, bridge by day', Icons.contrast),
            (
              ThemeChoice.night,
              'Night',
              'Bridge at night',
              Icons.dark_mode_outlined,
            ),
            (
              ThemeChoice.system,
              'System',
              'Follow the device',
              Icons.settings_suggest_outlined,
            ),
          ];
          return LbPage(
            maxWidth: 900,
            children: [
              SectionCard(
                title: 'Look',
                padding: const EdgeInsets.fromLTRB(
                  Lb.cardPad,
                  Lb.cardPad,
                  Lb.cardPad,
                  Lb.s1,
                ),
                children: [
                  RadioGroup<ThemeChoice>(
                    groupValue: current,
                    onChanged: (v) => v == null ? null : store.setTheme(v),
                    child: Column(
                      children: [
                        for (final (v, name, what, icon) in looks)
                          RadioListTile<ThemeChoice>(
                            value: v,
                            contentPadding: EdgeInsets.zero,
                            secondary: Icon(icon),
                            title: Text(name),
                            subtitle: Text(what),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Lb.s2),
              const SizedBox(height: Lb.s2),
              SectionCard(
                padding: const EdgeInsets.symmetric(vertical: Lb.s1),
                children: [
                  SwitchListTile(
                    secondary: const Icon(Icons.nights_stay_outlined),
                    title: const Text('Show the celestial tools'),
                    subtitle: const Text('Sight reduction, noon latitude, Polaris, almanac, star tools. Switch off if the ship carries no sextant; Sun and Moon times stay.'),
                    value: store.prefs['hideCelestial'] != true,
                    onChanged: (on) => store.setPref('hideCelestial', !on),
                  ),
                ],
              ),
              const SizedBox(height: Lb.s2),
              if (!kIsWeb) _LicenceCard(),
              SectionCard(
                padding: const EdgeInsets.symmetric(vertical: Lb.s1),
                children: [
                  if (!kIsWeb) ...[
                    ListTile(
                      leading: const Icon(Icons.system_update_outlined),
                      title: const Text('Check for updates'),
                      subtitle: Text(isAndroid ? 'Google Play Store' : 'PassPlan website'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => checkForUpdates(context),
                    ),
                    const Divider(indent: Lb.cardPad, endIndent: Lb.cardPad),
                  ],
                  if (!kIsWeb) ...[
                    ListTile(
                      leading: const Icon(Icons.lightbulb_outline),
                      title: const Text('Suggest an improvement'),
                      subtitle: const Text('Tell the author what to add or fix'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => showSuggest(context),
                    ),
                    const Divider(indent: Lb.cardPad, endIndent: Lb.cardPad),
                  ],
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: const Text('About'),
                    subtitle: const Text('PassPlan v$appVersion'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => showAboutDialog(
                      context: context,
                      applicationName: appName,
                      applicationVersion: 'v$appVersion',
                      children: const [
                        Text(
                          'Passage planning and bridge calculations for deck officers.\n\n'
                          'Made by John Winsome Munar, Master Mariner.\n\n'
                          'Website: captainmunar.com\n'
                          'GitHub: github.com/Trozovka',
                        ),
                        // The one place the app carries this note.
                        Padding(
                          padding: EdgeInsets.only(top: 16),
                          child: Text(
                            'A cross-check. The ship\'s approved equipment and publications remain the official tools.',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Lb.s3),
              Text('PassPlan v$appVersion', style: tt.bodySmall),
            ],
          );
        },
      ),
    );
  }
}

/// One click: tells the officer whether a newer PassPlan is out, and opens the
/// Play Store or the download page if so. Needs a connection; says so if none.
Future<void> checkForUpdates(BuildContext context) async {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const AlertDialog(
      content: Row(children: [
        SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 3)),
        SizedBox(width: 16),
        Expanded(child: Text('Checking for updates...')),
      ]),
    ),
  );
  String title, body;
  UpdateInfo? info;
  try {
    info = await fetchUpdateInfo();
    if (compareVersions(info.latest, appVersion) > 0) {
      title = 'PassPlan ${info.latest} is available';
      body = 'You have $appVersion.${info.notes.isEmpty ? '' : '\n\n${info.notes}'}';
    } else {
      title = 'You have the latest version';
      body = 'PassPlan $appVersion.';
      info = null;
    }
  } catch (_) {
    title = 'Could not check';
    body = 'No connection to the PassPlan website. Try again when you have internet (port Wi-Fi or ship email/internet).';
  }
  if (!context.mounted) return;
  Navigator.of(context).pop();
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: Text(info == null ? 'OK' : 'Later')),
        if (info != null)
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              openUpdate(info!);
            },
            child: Text(isAndroid ? 'Open Play Store' : 'Download'),
          ),
      ],
    ),
  );
}

class _LicenceCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final st = licence.state;
    final tt = Theme.of(context).textTheme;
    return SectionCard(title: 'Licence', children: [
      if (st.premium)
        StatusChip(LbStatus.ok('Pro on this computer${st.keyHint == null ? '' : ' (key ending ${st.keyHint})'}.'))
      else if (st.problem != null)
        StatusChip(LbStatus.check(st.problem!))
      else
        const StatusChip(LbStatus.note('Free version. Passage, compass, watchkeeping, ship-handling and engine tools are free.')),
      const SizedBox(height: Lb.s2),
      Wrap(spacing: Lb.s2, runSpacing: Lb.s1, children: [
        if (!st.premium && !isAndroid) FilledButton(onPressed: () => showPremium(context), child: const Text('Get Pro')),
        if (!st.premium) OutlinedButton(onPressed: () => enterLicenceKey(context), child: Text(isAndroid ? 'Enter a licence from support' : 'Enter licence key')),
        if (st.premium && st.keyHint != null)
          OutlinedButton(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Move Pro to another computer?'),
                  content: const Text('This computer goes back to the free version and frees one of your two places. Needs internet.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Move')),
                  ],
                ),
              );
              if (ok != true) return;
              try {
                await licence.release();
              } catch (e) {
                if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not reach the licence server: $e')));
              }
            },
            child: const Text('Move to another computer'),
          ),
      ]),
      const SizedBox(height: Lb.s1),
      FutureBuilder<String>(
        future: deviceHash(),
        builder: (context, snap) => snap.data == null
            ? const SizedBox.shrink()
            : Row(children: [
                Expanded(child: Text('Device code: ${snap.data!.substring(0, 12)}...', style: tt.bodySmall)),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: snap.data!));
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Device code copied.')));
                  },
                  icon: const Icon(Icons.copy, size: 18),
                  label: const Text('Copy'),
                ),
              ]),
      ),
      if (st.renewBy != null) ...[
        const SizedBox(height: Lb.s1),
        Text('Renews by itself when online. Works offline until ${st.renewBy!.day}/${st.renewBy!.month}/${st.renewBy!.year}.', style: tt.bodySmall),
      ],
    ]);
  }
}
