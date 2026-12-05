import 'package:core/core.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../passage/map_view.dart';
import '../passage/plan.dart';
import '../passage/plan_screens.dart';
import '../passage/sea_data.dart';
import '../screens/premium_sheet.dart';
import '../services/licence.dart';
import '../ui/components/components.dart';
import '../ui/nav_fields.dart';
import '../ui/theme/lb_theme.dart';
import '../ui/theme/tokens.dart';
import '../ui/tool_screen.dart';
import 'common.dart';

/// Canals shown first. A tick means the ship may use it.
const p2pCanals = ['suez', 'panama', 'kiel', 'corinth'];

/// Not used unless the Master ticks them: small canals with size limits.
const p2pOffAtFirst = {'kiel', 'corinth'};
const p2pDefaultSpeed = 12.0, p2pMinSpeed = 5.0, p2pMaxSpeed = 25.0;

/// Port to port: distance, time, ETA, fuel and a draft route between two
/// ports of the World Port Index, along the sea lanes.
class P2pTool extends ToolScreen {
  final PlanStore? plans;
  const P2pTool({super.key, super.store, super.useKeypad, this.plans});
  @override
  State<P2pTool> createState() => P2pState();
}

class P2pState extends ToolState<P2pTool> {
  SeaData? data;
  String? loadError;
  SeaPort? from, to;

  /// Passages the ship will NOT use (no tick on the page).
  final avoid = <String>{...p2pOffAtFirst};
  bool arctic = false;
  final dep = UtcInput();

  @override
  String get title => 'Port to port distance';
  @override
  String get toolKey => 'p2p';
  @override
  List<List<Object>>? get guide => const [
        ['Type the first letters of each port, or its UN/LOCODE (for example NLRTM), and pick it from the list. Add the country if several ports share a name.'],
        ['A tick means the ship may use that canal or strait. Take the tick off Suez and the route goes round the Cape.'],
        ['Set the speed, the departure time and the daily consumption. Distance, time, ETA and fuel change as you move the speed.'],
        ['The route is a draft with its waypoints on the map. ', Icons.route_outlined, 'Make a passage plan puts them in a new plan for you to check on the chart.'],
      ];

  @override
  List<Listenable> get extraListenables => [dep.listenable];

  @override
  Map<String, Object?> saveExtra() => {
        'from': from?.locode.isNotEmpty == true ? from!.locode : from?.label,
        'to': to?.locode.isNotEmpty == true ? to!.locode : to?.label,
        'avoid': avoid.toList(),
        'ticks': 2,
        'arctic': arctic,
        'dep': dep.toJson(),
      };
  Map<String, dynamic>? _saved;
  @override
  void loadExtra(Map<String, dynamic> j) {
    _saved = j;
    dep.load(j['dep']);
    if (lbParse(tc('spd').text) == null) tc('spd').text = p2pDefaultSpeed.toStringAsFixed(1);
    _restore();
  }

  void _restore() {
    final d = data, j = _saved;
    if (d == null) return;
    avoid.removeWhere((p) => !d.network.passes.contains(p));
    if (j == null) return;
    SeaPort? one(Object? q) => q is String && q.isNotEmpty ? d.ports.find(q).firstOrNull : null;
    from ??= one(j['from']);
    to ??= one(j['to']);
    // Entries saved by 1.5 had no Kiel or Corinth choice: those two start without a tick.
    if (j['ticks'] == 2) avoid.clear();
    avoid.addAll(((j['avoid'] as List?) ?? const []).cast<String>().where(d.network.passes.contains));
    arctic = j['arctic'] == true;
  }

  @override
  void initState() {
    final n = DateTime.now().toUtc();
    dep.value = DateTime.utc(n.year, n.month, n.day, n.hour);
    tc('spd', p2pDefaultSpeed.toStringAsFixed(1));
    super.initState();
    SeaData.load().then((d) {
      if (!mounted) return;
      setState(() {
        data = d;
        _restore();
      });
    }).catchError((Object e) {
      if (mounted) setState(() => loadError = 'The sea lane data could not be read.');
    });
  }

  @override
  void dispose() {
    super.dispose();
    dep.dispose();
  }

  /// Chooses the ports by text (used by tests and by restore).
  void choose(String fromText, String toText) => set(() {
        from = data?.ports.find(fromText).firstOrNull;
        to = data?.ports.find(toText).firstOrNull;
      });

  /// Speed in knots: what is typed, or 12 when the box is empty or wrong.
  double get speed {
    final v = lbParse(tc('spd').text);
    return v != null && v > 0 && v <= 60 ? v : p2pDefaultSpeed;
  }

  SeaRoute? _route;
  RoutePlan? _plan;
  String? _routeKey, _routeError;
  ({SeaRoute? route, String? error}) get answer {
    final d = data;
    if (d == null || from == null || to == null) return (route: null, error: null);
    final key = '${from!.label}|${to!.label}|${(avoid.toList()..sort()).join(',')}|$arctic';
    if (key != _routeKey) {
      _routeKey = key;
      try {
        _route = d.network.route(from!.position, to!.position, avoid: avoid.toList(), arctic: arctic).straightened(d.coast, 10);
        _plan = routePlanFromSea(_route!, from: from!.name, to: to!.name);
        _routeError = null;
      } on SeaRouteError catch (e) {
        _route = null;
        _plan = null;
        _routeError = e.message;
      }
    }
    return (route: _route, error: _routeError);
  }

  /// The waypoints shown on the map and in the list: the same ones the plan gets.
  RoutePlan? get draft => answer.route == null ? null : _plan;

  bool _wide(BuildContext context) => MediaQuery.sizeOf(context).width >= 900;

  Widget _picker(String label, SeaPort? value, ValueChanged<SeaPort?> onPicked) {
    final d = data!;
    return Autocomplete<SeaPort>(
      key: ValueKey('$label|${value?.label}'),
      initialValue: TextEditingValue(text: value?.label ?? ''),
      displayStringForOption: (p) => p.label,
      optionsBuilder: (v) => v.text.trim().length < 2 ? const Iterable<SeaPort>.empty() : d.ports.find(v.text).take(8),
      onSelected: onPicked,
      fieldViewBuilder: (context, controller, focus, onSubmit) => ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, v, _) {
          final typed = v.text.trim();
          final unknown = typed.length >= 3 && typed != value?.label && d.ports.find(typed).isEmpty;
          return TextField(
            controller: controller,
            focusNode: focus,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
              labelText: label,
              hintText: 'Port name or UN/LOCODE',
              helperText: unknown ? 'No port with this name. Type the first letters only, or the UN/LOCODE.' : null,
              helperMaxLines: 2,
              prefixIcon: const Icon(Icons.anchor),
              suffixIcon: value == null && typed.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        controller.clear();
                        if (value != null) onPicked(null);
                      }),
            ),
            // Enter takes the first port of the list, so a full name typed is enough.
            onSubmitted: (t) {
              final first = t.trim().length < 2 ? null : d.ports.find(t).firstOrNull;
              if (first != null && first.label != value?.label) {
                onPicked(first);
              } else {
                onSubmit();
              }
            },
          );
        },
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: Alignment.topLeft,
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 320, maxWidth: 440),
            child: ListView(padding: EdgeInsets.zero, shrinkWrap: true, children: [
              for (final p in options)
                ListTile(
                  dense: true,
                  title: Text(p.label),
                  subtitle: Text('${p.locode.isEmpty ? '' : '${p.locode}   '}${fmtLat(p.position.lat)}  ${fmtLon(p.position.lon)}${p.alternate.isEmpty ? '' : '\nAlso: ${p.alternate}'}'),
                  onTap: () => onSelected(p),
                ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _passChip(String key) => FilterChip(
        label: Text(seaPassNames[key] ?? key),
        selected: !avoid.contains(key),
        onSelected: (use) => set(() => use ? avoid.remove(key) : avoid.add(key)),
      );

  Widget _map(RoutePlan plan) => SectionCard(title: 'Route on the map', children: [
        SizedBox(height: 420, child: RouteMap(key: ValueKey('map|$_routeKey'), waypoints: plan.waypoints, inScroll: true)),
        const SizedBox(height: Lb.s1),
        Text('Drag to move. Wheel, pinch or + and - to zoom. The numbers are the waypoints of the route list.', style: Theme.of(context).textTheme.bodySmall),
      ]);

  @override
  List<Widget> inputs(BuildContext context) {
    if (loadError != null) return [StatusChip(LbStatus.error(loadError!))];
    if (data == null) return const [Padding(padding: EdgeInsets.all(Lb.s3), child: Center(child: CircularProgressIndicator()))];
    final tt = Theme.of(context).textTheme;
    final has = data!.network.passes.contains;
    final spd = speed.clamp(p2pMinSpeed, p2pMaxSpeed).toDouble();
    final plan = draft;
    return [
      SectionCard(title: 'Ports', children: [
        _picker('From', from, (p) => set(() => from = p)),
        gap,
        _picker('To', to, (p) => set(() => to = p)),
        gap,
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: from == null && to == null
                ? null
                : () => set(() {
                      final x = from;
                      from = to;
                      to = x;
                    }),
            icon: const Icon(Icons.swap_vert),
            label: const Text('Swap the two ports'),
          ),
        ),
      ]),
      gap,
      SectionCard(title: 'Passages the ship may use', children: [
        Text('A tick means the ship may use it. No tick: the route goes another way.', style: tt.bodySmall),
        const SizedBox(height: Lb.s1),
        Wrap(spacing: Lb.s1, runSpacing: Lb.s1, children: [
          for (final k in p2pCanals)
            if (has(k)) _passChip(k),
        ]),
        Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: const ValueKey('more-passages'),
            tilePadding: EdgeInsets.zero,
            childrenPadding: EdgeInsets.zero,
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            title: const Text('More passages'),
            subtitle: const Text('Straits and the Arctic'),
            children: [
              Wrap(spacing: Lb.s1, runSpacing: Lb.s1, children: [
                for (final k in seaPassNames.keys)
                  if (has(k) && !p2pCanals.contains(k)) _passChip(k),
              ]),
              const SizedBox(height: Lb.s1),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Allow the Arctic passages'),
                subtitle: const Text('Northwest Passage and Northern Sea Route. Off for a normal voyage.'),
                value: arctic,
                onChanged: (v) => set(() => arctic = v),
              ),
            ],
          ),
        ),
      ]),
      if (plan != null && _wide(context)) ...[gap, _map(plan)],
      gap,
      SectionCard(title: 'Speed', children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          SizedBox(width: 150, child: NumberField(label: 'Speed', unit: 'kn', controller: tc('spd'))),
          Expanded(
            child: Slider(
              key: const ValueKey('speed-slider'),
              value: spd,
              min: p2pMinSpeed,
              max: p2pMaxSpeed,
              divisions: ((p2pMaxSpeed - p2pMinSpeed) * 10).round(),
              label: '${spd.toStringAsFixed(1)} kn',
              inactiveColor: context.lb.c.border,
              onChanged: (v) => tc('spd').text = v.toStringAsFixed(1),
            ),
          ),
        ]),
        Text('Drag for steps of 0.1 kn, or type the speed. Days and hours change at once.', style: tt.bodySmall),
      ]),
      gap,
      SectionCard(title: 'Departure', children: [
        UtcField('Date and time of departure', dep, seconds: false, note: 'UTC (GMT). The ETA is given in UTC too.'),
      ]),
      gap,
      SectionCard(title: 'Consumption at sea', children: [
        twoUp(
          NumberField(label: 'Fuel oil per day', unit: 'mt', controller: tc('fo'), required: false),
          NumberField(label: 'Diesel per day', unit: 'mt', controller: tc('do'), required: false),
        ),
        const SizedBox(height: 4),
        Text('Leave empty if not needed.', style: tt.bodySmall),
      ]),
    ];
  }

  Future<void> _makePlan(BuildContext context, SeaRoute r) async {
    if (!licence.premium) {
      showPremium(context, feature: 'Passage plan');
      return;
    }
    final store = widget.plans ?? planStore;
    final route = routePlanFromSea(r, from: from!.name, to: to!.name);
    route.speed = speed;
    final plan = PassagePlan(route: route, info: {'from': from!.label, 'to': to!.label});
    await store.save(plan);
    if (context.mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => PlanEditor(plan: plan, plans: store, store: widget.store)));
  }

  String _through(SeaRoute r) => r.passes.isEmpty ? 'By open sea.' : 'Through: ${r.passes.map((p) => seaPassNames[p] ?? p).join(', ')}.';

  /// Whole hours of steaming, as "12 d 14 h".
  static String daysHours(double hours) {
    final h = hours.round();
    return '${h ~/ 24} d ${h % 24} h';
  }

  static String _day(DateTime t) => '${fmtDay(t)}  ${fmtClock(t)}';
  static String _when(DateTime t) => '${_day(t)} UTC';
  static String _course(double c) => '${(c.round() % 360).toString().padLeft(3, '0')}°';

  /// The route in plain text, for an email or a message.
  String routeText() {
    final r = answer.route, plan = draft;
    if (r == null || plan == null) return '';
    final hours = r.distanceNm / speed;
    final etd = dep.value;
    final fo = lbParse(tc('fo').text), dg = lbParse(tc('do').text);
    final b = StringBuffer()
      ..writeln('${from!.label} to ${to!.label}')
      ..writeln('Distance ${lbThousands(r.distanceNm, 0)} nm. ${_through(r)}')
      ..writeln('Speed ${speed.toStringAsFixed(1)} kn. Steaming time ${daysHours(hours)}.');
    if (etd != null) b.writeln('Departure ${_when(etd)}. ETA ${_when(etd.add(Duration(minutes: (hours * 60).round())))}.');
    if (fo != null && fo > 0) b.writeln('Fuel oil ${fo.toStringAsFixed(1)} mt per day, total ${lbThousands(fo * hours / 24, 1)} mt.');
    if (dg != null && dg > 0) b.writeln('Diesel ${dg.toStringAsFixed(1)} mt per day, total ${lbThousands(dg * hours / 24, 1)} mt.');
    b.writeln();
    final w = plan.waypoints;
    for (var i = 0; i < w.length; i++) {
      final leg = i == 0 ? '' : '   ${_course(plan.legTo(i).course)}  ${lbThousands(plan.legTo(i).distance, 0)} nm${w[i].leg == LegType.greatCircle ? ' GC' : ''}';
      b.writeln('${(i + 1).toString().padLeft(2)}  ${w[i].name.padRight(14)} ${fmtLat(w[i].lat)}  ${fmtLon(w[i].lon)}$leg');
    }
    b
      ..writeln()
      ..write('Draft route from PassPlan. Check every waypoint on the chart.');
    return b.toString();
  }

  Widget _routeList(BuildContext context, RoutePlan plan) {
    final tt = Theme.of(context).textTheme, c = context.lb.c;
    final w = plan.waypoints;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (var i = 0; i < w.length; i++) ...[
        if (i > 0) Divider(height: 12, color: c.border),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 28,
            height: 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
            child: Text('${i + 1}', style: tt.labelLarge?.copyWith(color: c.background, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: Lb.s1),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(w[i].name, style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
              Text('${fmtLat(w[i].lat)}   ${fmtLon(w[i].lon)}', style: lbNum(tt.bodyMedium)),
              if (i > 0)
                Text('Course ${_course(plan.legTo(i).course)}, ${lbThousands(plan.legTo(i).distance, 0)} nm from ${i == 1 ? w[0].name : 'waypoint $i'}${w[i].leg == LegType.greatCircle ? ' (great circle, first course)' : ''}',
                    style: tt.bodySmall),
            ]),
          ),
        ]),
      ],
    ]);
  }

  @override
  List<Widget> results(BuildContext context) {
    if (data == null) return const [];
    if (from == null || to == null) return needs('Choose the two ports.');
    final a = answer;
    if (a.route == null) return needs(a.error ?? 'No route found.', error: true);
    final r = a.route!, plan = draft!;
    final tt = Theme.of(context).textTheme;
    final hours = r.distanceNm / speed;
    final etd = dep.value;
    final fo = lbParse(tc('fo').text), dg = lbParse(tc('do').text);
    final text = routeText();
    return [
      SectionCard(children: [
        ResultHero(
          label: '${from!.name} to ${to!.name}',
          value: lbThousands(r.distanceNm, 0),
          unit: 'nm',
          caption: _through(r),
        ),
        gap,
        ResultHero(label: 'Steaming time at ${speed.toStringAsFixed(1)} kn', value: daysHours(hours), unit: '', caption: '${lbThousands(hours, 1)} hours'),
        gap,
        BreakdownTable(title: 'Departure, ETA and fuel', initiallyOpen: true, rows: [
          BreakdownRow('Departure', etd == null ? 'Check the time' : _day(etd), etd == null ? '' : 'UTC'),
          BreakdownRow('ETA', etd == null ? '-' : _day(etd.add(Duration(minutes: (hours * 60).round()))), etd == null ? '' : 'UTC', strong: true),
          if (fo != null && fo > 0) BreakdownRow('Fuel oil, ${fo.toStringAsFixed(1)} mt per day', lbThousands(fo * hours / 24, 1), 'mt', strong: true),
          if (dg != null && dg > 0) BreakdownRow('Diesel, ${dg.toStringAsFixed(1)} mt per day', lbThousands(dg * hours / 24, 1), 'mt', strong: true),
        ]),
      ]),
      if (!_wide(context)) ...[gap, _map(plan)],
      gap,
      SectionCard(children: [
        FilledButton.icon(
          onPressed: () => _makePlan(context, r),
          icon: const Icon(Icons.route_outlined),
          label: const Text('Make a passage plan from this route'),
        ),
        if (!licence.premium) const Padding(padding: EdgeInsets.only(top: 6), child: Align(alignment: Alignment.centerLeft, child: ProTag())),
        const SizedBox(height: Lb.s1),
        const StatusChip(LbStatus.check(seaDraftNote)),
      ]),
      gap,
      SectionCard(title: 'Route list (${plan.waypoints.length} waypoints)', children: [
        _routeList(context, plan),
        const SizedBox(height: Lb.s1),
        Text('Ports joined to the sea lanes at ${r.startJoinNm.toStringAsFixed(1)} and ${r.endJoinNm.toStringAsFixed(1)} nm.', style: tt.bodySmall),
      ]),
      gap,
      SectionCard(title: 'Route as text', children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(Lb.s1),
          decoration: BoxDecoration(color: context.lb.c.background, borderRadius: BorderRadius.circular(8), border: Border.all(color: context.lb.c.border)),
          child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: SelectableText(text, style: lbNum(tt.bodySmall))),
        ),
        const SizedBox(height: Lb.s1),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.tonalIcon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(const SnackBar(content: Text('Route copied. Paste it in an email or a message.')));
              }
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy'),
          ),
        ),
      ]),
    ];
  }
}
