import 'package:core/core.dart';
import 'package:material_ui/material_ui.dart';

import '../store.dart';
import '../ui/components/components.dart';
import '../ui/theme/lb_theme.dart';
import '../ui/theme/tokens.dart';
import '../ui/theme_menu.dart';
import '../widgets.dart';

/// Type one value; every other unit of the group is shown at once.
class UnitConverterScreen extends StatefulWidget {
  final AppStore? store;
  const UnitConverterScreen({super.key, this.store});
  @override
  State<UnitConverterScreen> createState() => UnitConverterScreenState();
}

class UnitConverterScreenState extends State<UnitConverterScreen> {
  int group = 0;
  int from = 0;
  final value = TextEditingController(text: '1');

  /// The value converted to unit [i] of the current group (null if no value).
  double? resultFor(int i) {
    final v = lbParse(value.text);
    final g = unitGroups[group];
    return v == null ? null : g.convert(v, g.units[from], g.units[i]);
  }

  /// Redraw after entries are changed from outside (tests).
  void refresh() => setState(() {});

  /// Tests: pick a group.
  void setGroupForTest(int i) => setState(() {
        group = i;
        from = 0;
      });

  @override
  void initState() {
    super.initState();
    value.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    value.dispose();
    super.dispose();
  }

  String _fmt(double v) {
    final a = v.abs();
    final d = a == 0 ? 0 : a >= 1000 ? 2 : a >= 1 ? 4 : 6;
    return lbThousands(v, d);
  }

  @override
  Widget build(BuildContext context) {
    final lb = context.lb;
    final tt = Theme.of(context).textTheme;
    final g = unitGroups[group];
    final src = g.units[from];
    final v = lbParse(value.text);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Unit converter'),
        actions: [if (widget.store != null) ThemeMenuButton(store: widget.store!), const SizedBox(width: Lb.s1)],
      ),
      body: LbPage(maxWidth: 900, children: [
        Wrap(spacing: Lb.s1, runSpacing: Lb.s1, children: [
          for (final (i, x) in unitGroups.indexed)
            ChoiceChip(
              label: Text(x.name),
              selected: i == group,
              labelStyle: tt.labelLarge?.copyWith(color: i == group ? lb.c.onFill : lb.c.text),
              selectedColor: lb.c.fill,
              showCheckmark: false,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              onSelected: (_) => setState(() {
                group = i;
                from = 0;
              }),
            ),
        ]),
        const SizedBox(height: Lb.s3),
        SectionCard(children: [
          NumberField(label: 'Value', unit: src.symbol, controller: value, allowNegative: g.name == 'Temperature'),
          const SizedBox(height: Lb.s2),
          Text('From', style: tt.labelMedium?.copyWith(color: lb.c.textSecondary)),
          const SizedBox(height: 6),
          DropdownButtonFormField<int>(
            initialValue: from,
            key: ValueKey(group),
            isExpanded: true,
            style: tt.bodyLarge,
            items: [for (final (i, u) in g.units.indexed) DropdownMenuItem(value: i, child: Text('${u.name} (${u.symbol})'))],
            onChanged: (i) => setState(() => from = i ?? 0),
          ),
        ]),
        const SizedBox(height: Lb.s2),
        SectionCard(children: [
          if (v == null)
            const StatusChip(LbStatus.note('Type a number.'))
          else
            for (final (i, u) in g.units.indexed)
              if (i != from)
                Container(
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: lb.c.border))),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Expanded(child: Text(u.name, style: tt.bodyLarge?.copyWith(color: lb.c.textSecondary))),
                    Text(_fmt(g.convert(v, src, u)), style: lbNum(tt.headlineMedium)),
                    SizedBox(width: 72, child: Text('  ${u.symbol}', style: tt.labelMedium?.copyWith(color: lb.c.textSecondary))),
                  ]),
                ),
        ]),
      ]),
    );
  }
}
