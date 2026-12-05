import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';

import 'ui/theme/tokens.dart';

/// The look. System = Day when the device is light, Dusk when it is dark.
enum ThemeChoice { system, day, dusk, night }

/// App settings and each tool's last entries (autosaved). PassPlan keeps no
/// ship file; everything stays on this device.
class AppStore extends ChangeNotifier {
  ThemeChoice? themeChoice;
  final Map<String, dynamic> prefs = {};
  final Map<String, dynamic> lastRun = {};
  Directory? _base;
  File? _settings;

  Future<void> load() async {
    final base = await getApplicationSupportDirectory();
    _base = base;
    _settings = File('${base.path}${Platform.pathSeparator}settings.json');
    try {
      final m = jsonDecode(await _settings!.readAsString()) as Map<String, dynamic>;
      themeChoice = ThemeChoice.values.asNameMap()[m['theme']];
      if (m['prefs'] is Map<String, dynamic>) prefs.addAll(m['prefs'] as Map<String, dynamic>);
      if (m['lastRun'] is Map<String, dynamic>) lastRun.addAll(m['lastRun'] as Map<String, dynamic>);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> _write() async {
    try {
      await _settings?.writeAsString(jsonEncode({'theme': themeChoice?.name, 'prefs': prefs, 'lastRun': lastRun}));
    } catch (_) {}
  }

  Future<void> setTheme(ThemeChoice c) async {
    themeChoice = c;
    notifyListeners();
    await _write();
  }

  Future<void> setPref(String k, Object? v) async {
    prefs[k] = v;
    notifyListeners();
    await _write();
  }

  DateTime? lastRunOf(String tool) => DateTime.tryParse('${lastRun[tool]}');

  Future<void> recordRun(String tool) async {
    lastRun[tool] = DateTime.now().toIso8601String();
    notifyListeners();
    await _write();
  }

  LbPalette paletteFor(Brightness device, LbPalette fallback) => switch (themeChoice) {
        null => fallback,
        ThemeChoice.day => LbPalette.day,
        ThemeChoice.dusk => LbPalette.dusk,
        ThemeChoice.night => LbPalette.night,
        ThemeChoice.system => device == Brightness.dark ? LbPalette.dusk : LbPalette.day,
      };

  File? _draft(String tool) => _base == null ? null : File('${_base!.path}${Platform.pathSeparator}${tool}_entries.json');

  Future<Map<String, dynamic>?> loadDraft(String tool) async {
    try {
      final f = _draft(tool);
      if (f == null || !await f.exists()) return null;
      return jsonDecode(await f.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveDraft(String tool, Map<String, dynamic> data) async {
    try {
      final f = _draft(tool);
      if (f == null) return;
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(data), flush: true);
      await tmp.rename(f.path);
    } catch (_) {}
  }
}
