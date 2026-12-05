import 'package:material_ui/material_ui.dart';

import '../help_content.dart';
import '../store.dart';
import '../ui/components/components.dart';
import '../ui/theme/lb_theme.dart';
import '../ui/theme/tokens.dart';
import '../ui/theme_menu.dart';
import '../widgets.dart';

/// Help: short guides, the method and formulas, glossary and references.
/// Text only and offline.
class HelpScreen extends StatelessWidget {
  final AppStore? store;
  const HelpScreen({super.key, this.store});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Help'),
        actions: [if (store != null) ThemeMenuButton(store: store!), const SizedBox(width: Lb.s1)],
      ),
      body: LbPage(maxWidth: 900, children: [
        for (final g in helpGroups) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, Lb.s2, 4, Lb.s1),
            child: Text(g.title, style: tt.titleLarge),
          ),
          SectionCard(
            padding: const EdgeInsets.symmetric(horizontal: Lb.cardPad, vertical: Lb.s1),
            children: [
              for (final (i, s) in g.sections.indexed) ...[
                if (i > 0) const Divider(),
                _Section(s),
              ],
            ],
          ),
        ],
        const SizedBox(height: Lb.s3),
        const StatusChip(LbStatus.note('A full guide with pictures will be on the PassPlan website.')),
        const SizedBox(height: Lb.s2),
      ]),
    );
  }
}

class _Section extends StatefulWidget {
  final HelpSection s;
  const _Section(this.s);
  @override
  State<_Section> createState() => _SectionState();
}

class _SectionState extends State<_Section> {
  bool open = false;
  @override
  Widget build(BuildContext context) {
    final lb = context.lb;
    final tt = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      InkWell(
        borderRadius: BorderRadius.circular(Lb.radiusInput),
        onTap: () => setState(() => open = !open),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Lb.touch),
          child: Row(children: [
            Expanded(child: Text(widget.s.title, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
            AnimatedRotation(
              turns: open ? 0.5 : 0,
              duration: Lb.motion,
              child: Icon(Icons.expand_more, color: lb.c.accent),
            ),
          ]),
        ),
      ),
      AnimatedSize(
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : Lb.motion,
        curve: Lb.motionCurve,
        alignment: Alignment.topCenter,
        child: !open
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: const EdgeInsets.only(bottom: Lb.s2),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  for (final p in widget.s.body)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Lb.s1),
                      child: p.startsWith('= ')
                          ? Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                border: Border(left: BorderSide(color: lb.c.brass, width: 3)),
                              ),
                              child: Text(p.substring(2), style: tt.bodyMedium?.copyWith(fontFamily: Lb.fontMono)),
                            )
                          : Text(p, style: tt.bodyMedium),
                    ),
                ]),
              ),
      ),
    ]);
  }
}
