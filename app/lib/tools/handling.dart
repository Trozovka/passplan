import 'dart:math' as m;

import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/components/components.dart';
import '../ui/nav_fields.dart';
import '../ui/tool_screen.dart';
import 'common.dart';

// ------------------------------------------------------------ squat and UKC

class SquatTool extends ToolScreen {
  const SquatTool({super.key, super.store, super.useKeypad});
  @override
  State<SquatTool> createState() => SquatState();
}

class SquatState extends ToolState<SquatTool> {
  bool confined = false;
  @override
  String get title => 'Squat and under-keel clearance';
  @override
  String get toolKey => 'squat';
  @override
  List<List<Object>>? get guide => const [
        ['Ship: the deepest draft and the block coefficient (from the stability booklet, at this draft).'],
        ['Water: the charted depth, the height of tide, your speed through the water, and open water or confined channel.'],
        ['The answer gives the squat and the under-keel clearance. With the UKC your company or the port requires, it also gives the highest speed that keeps it.'],
      ];
  @override
  Map<String, Object?> saveExtra() => {'confined': confined};
  @override
  void loadExtra(Map<String, dynamic> j) => confined = j['confined'] == true;

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'Ship', children: [
          twoUp(NumberField(label: 'Deepest draft', unit: 'm', controller: tc('draft')), NumberField(label: 'Block coefficient Cb', unit: '', controller: tc('cb', '0.82'))),
          gap,
          NumberField(label: 'Speed through the water', unit: 'kn', controller: tc('speed')),
        ]),
        gap,
        SectionCard(title: 'Water', children: [
          twoUp(NumberField(label: 'Charted depth', unit: 'm', controller: tc('depth')), NumberField(label: 'Height of tide', unit: 'm', controller: tc('tide', '0'), allowNegative: true)),
          gap,
          NumberField(label: 'UKC required (company / port)', unit: 'm', controller: tc('req'), required: false),
          gap,
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [ButtonSegment(value: false, label: Text('Open water')), ButtonSegment(value: true, label: Text('Confined channel'))],
            selected: {confined},
            onSelectionChanged: (s) => set(() => confined = s.first),
          ),
        ]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    double? v(String k) => lbParse(tc(k).text);
    if (['draft', 'cb', 'speed', 'depth', 'tide'].any((k) => v(k) == null)) return needs('Enter draft, Cb, speed, depth and tide.');
    final sq = squat(cb: v('cb')!, speed: v('speed')!, confined: confined);
    final u = ukc(chartedDepth: v('depth')!, tide: v('tide')!, draft: v('draft')!, squat: sq);
    final req = v('req');
    LbStatus st;
    if (u <= 0) {
      st = const LbStatus.error('No water under the keel at this speed. Slow down or wait for the tide.');
    } else if (req != null && u < req) {
      st = LbStatus.error('Under the required ${req.toStringAsFixed(2)} m.');
    } else {
      st = LbStatus.ok(req == null ? 'Water under the keel.' : 'Meets the required ${req.toStringAsFixed(2)} m.');
    }
    return [
      SectionCard(children: [
        ResultHero(label: 'Under-keel clearance', value: u.toStringAsFixed(2), unit: 'm', status: st),
        gap,
        ResultHero(label: 'Squat', value: sq.toStringAsFixed(2), unit: 'm', caption: 'Barrass: Cb x V² / ${confined ? 50 : 100}'),
        if (req != null) ...[
          gap,
          Text('Highest speed for ${req.toStringAsFixed(2)} m UKC: ${maxSpeedForUkc(cb: v('cb')!, chartedDepth: v('depth')!, tide: v('tide')!, draft: v('draft')!, requiredUkc: req, confined: confined).toStringAsFixed(1)} kn'),
        ],
      ]),
    ];
  }
}

// ------------------------------------------------------------ anchoring

class AnchorTool extends ToolScreen {
  const AnchorTool({super.key, super.store, super.useKeypad});
  @override
  State<AnchorTool> createState() => AnchorState();
}

class AnchorState extends ToolState<AnchorTool> {
  @override
  String get title => 'Anchoring';
  @override
  String get toolKey => 'anchor';

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(children: [
          twoUp(NumberField(label: 'Depth of water', unit: 'm', controller: tc('depth')), NumberField(label: 'Hawse pipe above water', unit: 'm', controller: tc('hawse', '8'))),
          gap,
          twoUp(NumberField(label: 'Scope ratio', unit: ': 1', controller: tc('ratio', '6')), NumberField(label: 'Length overall', unit: 'm', controller: tc('loa'))),
          gap,
          NumberField(label: 'Shackles to veer (optional)', unit: 'sh', controller: tc('sh'), required: false, hint: 'For the swinging circle; 1 shackle = 27.5 m'),
        ]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    double? v(String k) => lbParse(tc(k).text);
    if (v('depth') == null || v('hawse') == null || v('ratio') == null) return needs('Enter depth, hawse height and scope ratio.');
    final c = chainForScope(depth: v('depth')!, hawseAboveWater: v('hawse')!, ratio: v('ratio')!);
    final rule = chainRuleOfThumb(v('depth')!);
    final veer = v('sh') == null ? c.metres : v('sh')! * 27.5;
    final out = <Widget>[
      SectionCard(children: [
        ResultHero(label: 'Chain to veer', value: c.shackles.toStringAsFixed(1), unit: 'shackles', caption: '${c.metres.toStringAsFixed(0)} m for ${v('ratio')!.toStringAsFixed(0)} : 1'),
        gap,
        StatusChip(LbStatus.note('Rule of thumb 39 x √depth: ${rule.toStringAsFixed(0)} m (${(rule / 27.5).toStringAsFixed(1)} shackles). Veer more in strong wind or poor holding.')),
      ]),
    ];
    if (v('loa') != null) {
      final r = swingingRadius(chainLength: veer, depth: v('depth')!, hawseAboveWater: v('hawse')!, loa: v('loa')!);
      out.addAll([
        gap,
        SectionCard(children: [ResultHero(label: 'Swinging circle radius', value: r.toStringAsFixed(0), unit: 'm', caption: '${(r / 1852).toStringAsFixed(2)} nm: keep this clear of dangers and other ships')]),
      ]);
    }
    return out;
  }
}

// ------------------------------------------------------------ tides

class TideTool extends ToolScreen {
  const TideTool({super.key, super.store, super.useKeypad});
  @override
  State<TideTool> createState() => TideState();
}

class TideState extends ToolState<TideTool> {
  final t1 = UtcInput(), t2 = UtcInput(), at = UtcInput();
  @override
  String get title => 'Tides: height and time';
  @override
  String get toolKey => 'tide';
  @override
  List<Listenable> get extraListenables => [t1.listenable, t2.listenable, at.listenable];
  @override
  Map<String, Object?> saveExtra() => {'t1': t1.toJson(), 't2': t2.toJson(), 'at': at.toJson()};
  @override
  void loadExtra(Map<String, dynamic> j) {
    t1.load(j['t1']);
    t2.load(j['t2']);
    at.load(j['at']);
  }

  @override
  void dispose() {
    t1.dispose();
    t2.dispose();
    at.dispose();
    super.dispose();
  }

  @override
  List<Widget> inputs(BuildContext context) => [
        SectionCard(title: 'First tide (from the tide table)', children: [UtcField('Time', t1), gap, NumberField(label: 'Height', unit: 'm', controller: tc('h1'), allowNegative: true)]),
        gap,
        SectionCard(title: 'Next tide', children: [UtcField('Time', t2), gap, NumberField(label: 'Height', unit: 'm', controller: tc('h2'), allowNegative: true)]),
        gap,
        SectionCard(title: 'Questions', children: [
          UtcField('Height at this time', at),
          gap,
          NumberField(label: 'Time when the tide reaches', unit: 'm', controller: tc('want'), allowNegative: true, required: false, hint: 'e.g. the height you need for UKC'),
        ]),
        gap,
        SectionCard(title: 'Tidal window for my draft (fills the height above if it is empty)', children: [
          twoUp(NumberField(label: 'Deepest draft', unit: 'm', controller: tc('wdraft'), required: false), NumberField(label: 'Least charted depth', unit: 'm', controller: tc('wdepth'), required: false)),
          gap,
          twoUp(NumberField(label: 'UKC required', unit: 'm', controller: tc('wukc'), required: false), NumberField(label: 'Squat and other allowances', unit: 'm', controller: tc('wsq', '0'), required: false)),
        ]),
      ];

  @override
  List<Widget> results(BuildContext context) {
    final a = t1.value, b = t2.value, h1 = lbParse(tc('h1').text), h2 = lbParse(tc('h2').text);
    if (a == null || b == null || h1 == null || h2 == null) return needs('Enter both tides: times and heights.');
    if (!b.isAfter(a)) return needs('The next tide must be after the first.', error: true);
    final e1 = TideEvent(a, h1), e2 = TideEvent(b, h2);
    final out = <Widget>[];
    final q = at.value;
    if (q != null && !q.isBefore(a) && !q.isAfter(b)) {
      out.add(SectionCard(children: [ResultHero(label: 'Height at ${fmtUtc(q).substring(11, 16)} UTC', value: heightAt(e1, e2, q).toStringAsFixed(2), unit: 'm')]));
    } else if (q != null) {
      out.addAll(needs('The time asked is outside the two tides.'));
    }
    var want = lbParse(tc('want').text);
    final wd = lbParse(tc('wdraft').text), wz = lbParse(tc('wdepth').text), wu = lbParse(tc('wukc').text);
    if (want == null && wd != null && wz != null && wu != null) {
      want = tideNeeded(draft: wd, chartedDepth: wz, ukc: wu, squat: lbParse(tc('wsq').text) ?? 0);
      out.addAll([
        if (out.isNotEmpty) gap,
        SectionCard(children: [
          ResultHero(label: 'Height of tide needed', value: want.toStringAsFixed(2), unit: 'm', caption: 'Draft + squat and allowances + UKC - charted depth'),
          if (want <= m.min(h1, h2)) ...[gap, const StatusChip(LbStatus.ok('Enough water at any time between these two tides.'))],
        ]),
      ]);
    }
    if (want != null) {
      final w = tidalWindow(e1, e2, want);
      out.addAll([
        gap,
        SectionCard(children: [
          if (w.from == null)
            StatusChip(LbStatus.error('The tide does not reach ${want.toStringAsFixed(2)} m between these tides.'))
          else
            ResultHero(label: 'At least ${want.toStringAsFixed(2)} m of tide', value: '${fmtUtc(w.from!).substring(11, 16)}-${fmtUtc(w.until!).substring(11, 16)}', unit: 'UTC'),
        ]),
      ]);
    }
    out.addAll([gap, const StatusChip(LbStatus.note('Cosine-curve method between high and low water. Use the port\'s own tidal curve where the tide table gives one.'))]);
    return out;
  }
}
