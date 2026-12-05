import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../store.dart';
import 'components/components.dart';
import 'theme/lb_theme.dart';
import 'theme/tokens.dart';
import 'theme_menu.dart';

/// Base for every PassPlan tool: autosave of entries, big keypad on phones,
/// inputs left and live result right on wide screens, Ctrl+S.
abstract class ToolScreen extends StatefulWidget {
  final AppStore? store;
  final bool? useKeypad;
  const ToolScreen({super.key, this.store, this.useKeypad});
}

abstract class ToolState<W extends ToolScreen> extends State<W> {
  String get title;
  String get toolKey;

  /// "How this page works" for tools that are not obvious at first sight.
  /// null (the default) = no guide: most calculators explain themselves.
  List<List<Object>>? get guide => null;
  String? get guideNote => null;
  List<Widget> inputs(BuildContext context);
  List<Widget> results(BuildContext context);

  /// Extra state beyond text boxes (choices, positions, times).
  Map<String, Object?> saveExtra() => const {};
  void loadExtra(Map<String, dynamic> j) {}
  List<Listenable> get extraListenables => const [];

  final _texts = <String, TextEditingController>{};
  final keypad = KeypadController();
  Timer? _timer;
  bool _loaded = false;

  /// A text box that is autosaved under [key].
  TextEditingController tc(String key, [String initial = '']) => _texts.putIfAbsent(key, () {
        final c = TextEditingController(text: initial);
        c.addListener(changed);
        return c;
      });

  void changed() {
    if (!mounted) return;
    setState(() {});
    if (!_loaded) return;
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 300), _save);
  }

  /// All text boxes as they are now (for "save this calculation").
  Map<String, String> snapshotTexts() => {for (final e in _texts.entries) e.key: e.value.text};

  /// Put saved text boxes back.
  void restoreTexts(Map<dynamic, dynamic> m) {
    for (final e in m.entries) {
      tc('${e.key}').text = '${e.value}';
    }
  }

  /// For choices and toggles: change state and autosave.
  void set(void Function() f) {
    setState(f);
    changed();
  }

  Future<void> _save() async => widget.store?.saveDraft(toolKey, {
        'texts': {for (final e in _texts.entries) e.key: e.value.text},
        ...saveExtra(),
      });

  @override
  void initState() {
    super.initState();
    for (final l in extraListenables) {
      l.addListener(changed);
    }
    _load();
  }

  Future<void> _load() async {
    final j = await widget.store?.loadDraft(toolKey);
    if (j != null) {
      final t = (j['texts'] as Map?) ?? const {};
      for (final e in t.entries) {
        tc(e.key as String).text = '${e.value}';
      }
      loadExtra(j);
    }
    _loaded = true;
    widget.store?.recordRun(toolKey);
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _timer?.cancel();
    _save();
    for (final l in extraListenables) {
      l.removeListener(changed);
    }
    for (final c in _texts.values) {
      c.dispose();
    }
    keypad.dispose();
    super.dispose();
  }

  /// Redraw after entries are changed from outside (tests).
  void refresh() => setState(() {});

  bool get _keypadOn =>
      widget.useKeypad ??
      (!kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS));

  /// The general note lives once in Settings > About, not under every tool.
  Widget disclaimer(BuildContext context) => const SizedBox.shrink();

  /// Standard "still needed / problem" result card.
  List<Widget> needs(String text, {bool error = false}) => [
        SectionCard(children: [StatusChip(error ? LbStatus.error(text) : LbStatus.note(text))]),
      ];

  @override
  Widget build(BuildContext context) {
    final scaffold = Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [if (widget.store != null) ThemeMenuButton(store: widget.store!), const SizedBox(width: Lb.s1)],
      ),
      body: LayoutBuilder(builder: (context, box) {
        final g = guide;
        final ins = [
          if (g != null) ...[
            GuideCard(pageKey: toolKey, prefs: widget.store?.prefs, setPref: widget.store?.setPref, steps: g, note: guideNote),
            const SizedBox(height: Lb.s2),
          ],
          ...inputs(context),
        ];
        final res = [...results(context), disclaimer(context)];
        if (box.maxWidth >= 900) {
          final lb = context.lb;
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: ListView(padding: const EdgeInsets.all(Lb.s3), children: ins)),
            Container(
              width: box.maxWidth >= 1300 ? 480 : 400,
              decoration: BoxDecoration(border: Border(left: BorderSide(color: lb.c.border))),
              child: ListView(padding: const EdgeInsets.all(Lb.s3), children: res),
            ),
          ]);
        }
        return ListView(padding: const EdgeInsets.all(Lb.s2), children: [...ins, const SizedBox(height: Lb.s2), ...res]);
      }),
      bottomNavigationBar: _keypadOn
          ? ListenableBuilder(
              listenable: keypad,
              builder: (context, _) => keypad.active == null
                  ? const SizedBox.shrink()
                  : NumericKeypad(controller: keypad, onNext: () => FocusManager.instance.primaryFocus?.nextFocus()),
            )
          : null,
    );
    final withKeys = CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save},
      child: Focus(autofocus: true, child: scaffold),
    );
    return _keypadOn ? KeypadScope(controller: keypad, child: withKeys) : withKeys;
  }
}
