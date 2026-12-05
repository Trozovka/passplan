import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/components/components.dart';
import '../ui/tool_screen.dart';
import 'common.dart';

class SlipTool extends ToolScreen {
  const SlipTool({super.key, super.store, super.useKeypad});
  @override
  State<SlipTool> createState() => SlipState();
}

class SlipState extends ToolState<SlipTool> {
  @override
  String get title => 'Propeller slip';
  @override
  String get toolKey => 'slip';
  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(children: [
          twoUp(NumberField(label: 'Propeller pitch', unit: 'm', controller: tc('pitch')), NumberField(label: 'Average revolutions', unit: 'rpm', controller: tc('rpm'))),
          gap,
          twoUp(NumberField(label: 'Hours', unit: 'h', controller: tc('hours', '24')), NumberField(label: 'Observed distance', unit: 'nm', controller: tc('obs'))),
        ]),
      ];
  @override
  List<Widget> results(BuildContext context) {
    double? v(String k) => lbParse(tc(k).text);
    if (['pitch', 'rpm', 'hours', 'obs'].any((k) => v(k) == null)) return needs('Enter pitch, revolutions, hours and the observed distance.');
    final ed = engineDistance(pitch: v('pitch')!, rpm: v('rpm')!, hours: v('hours')!);
    final s = slipPercent(engineDistance: ed, observedDistance: v('obs')!);
    return [
      SectionCard(children: [
        ResultHero(label: 'Apparent slip', value: s.toStringAsFixed(1), unit: '%', status: s < 0 ? const LbStatus.note('Negative slip: a following current or wind.') : null),
        gap,
        Text('Engine distance ${ed.toStringAsFixed(1)} nm; engine speed ${(ed / v('hours')!).toStringAsFixed(2)} kn; observed ${(v('obs')! / v('hours')!).toStringAsFixed(2)} kn'),
      ]),
    ];
  }
}

class FuelTool extends ToolScreen {
  const FuelTool({super.key, super.store, super.useKeypad});
  @override
  State<FuelTool> createState() => FuelState();
}

class FuelState extends ToolState<FuelTool> {
  @override
  String get title => 'Fuel: consumption and endurance';
  @override
  String get toolKey => 'fuel';
  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'Present', children: [
          twoUp(NumberField(label: 'Speed', unit: 'kn', controller: tc('v1')), NumberField(label: 'Daily consumption', unit: 'mt', controller: tc('c1'))),
          gap,
          NumberField(label: 'Fuel on board (ROB)', unit: 'mt', controller: tc('rob'), required: false),
          gap,
          NumberField(label: 'Reserve to keep', unit: 'mt', controller: tc('res', '0'), required: false),
        ]),
        gap,
        SectionCard(title: 'Planned', children: [
          twoUp(NumberField(label: 'New speed', unit: 'kn', controller: tc('v2'), required: false), NumberField(label: 'Distance', unit: 'nm', controller: tc('dist'), required: false)),
          gap,
          NumberField(label: 'Weather margin', unit: '%', controller: tc('margin', '5'), required: false),
        ]),
      ];
  @override
  List<Widget> results(BuildContext context) {
    double? v(String k) => lbParse(tc(k).text);
    if (v('v1') == null || v('c1') == null) return needs('Enter the present speed and daily consumption.');
    final v2 = v('v2') ?? v('v1')!;
    final c2 = dailyConsumptionAtSpeed(c1: v('c1')!, v1: v('v1')!, v2: v2);
    final rows = <BreakdownRow>[
      BreakdownRow('Daily consumption at ${v2.toStringAsFixed(1)} kn (cube law)', c2.toStringAsFixed(1), 'mt'),
    ];
    final cards = <Widget>[ResultHero(label: 'Daily at ${v2.toStringAsFixed(1)} kn', value: c2.toStringAsFixed(1), unit: 'mt/day')];
    if (v('dist') != null) {
      final need = fuelForPassage(distance: v('dist')!, speed: v2, daily: c2, marginPercent: v('margin') ?? 0);
      cards.addAll([gap, ResultHero(label: 'Fuel for the passage', value: need.toStringAsFixed(1), unit: 'mt', caption: '${(v('dist')! / v2 / 24).toStringAsFixed(1)} days at sea')]);
      if (v('rob') != null) {
        final left = v('rob')! - need;
        cards.addAll([gap, StatusChip(left >= (v('res') ?? 0) ? LbStatus.ok('${left.toStringAsFixed(1)} mt left on arrival.') : LbStatus.error('Short: only ${left.toStringAsFixed(1)} mt on arrival, reserve ${(v('res') ?? 0).toStringAsFixed(0)} mt.'))]);
      }
    }
    if (v('rob') != null) {
      rows.add(BreakdownRow('Endurance at ${v2.toStringAsFixed(1)} kn', enduranceDays(rob: v('rob')!, daily: c2, reserve: v('res') ?? 0).toStringAsFixed(1), 'days'));
    }
    return [SectionCard(children: cards), gap, SectionCard(children: [BreakdownTable(initiallyOpen: true, rows: rows)])];
  }
}
