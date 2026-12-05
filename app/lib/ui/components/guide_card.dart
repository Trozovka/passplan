import 'package:material_ui/material_ui.dart';

import '../theme/lb_theme.dart';
import '../theme/tokens.dart';

/// "How this page works": a short numbered guide at the top of a page.
///
/// On a phone it is one slim line that opens when tapped, so it never crowds
/// the page. On a wide screen it starts open. The user's choice is remembered
/// per page ([pageKey]) when [prefs] and [setPref] are given.
///
/// Each step is a list of words and icons: `['Press ', Icons.save, 'Save.']`.
/// Use the icons the page itself shows, so the eye finds them.
class GuideCard extends StatefulWidget {
  final String pageKey;
  final List<List<Object>> steps;
  final String? note;
  final Map<String, dynamic>? prefs;
  final Future<void> Function(String key, Object? value)? setPref;
  const GuideCard({super.key, required this.pageKey, required this.steps, this.note, this.prefs, this.setPref});
  @override
  State<GuideCard> createState() => _GuideCardState();
}

class _GuideCardState extends State<GuideCard> {
  bool? _open;

  @override
  Widget build(BuildContext context) {
    final lb = context.lb;
    final tt = Theme.of(context).textTheme;
    final key = 'guide_${widget.pageKey}';
    final open = _open ?? widget.prefs?[key] as bool? ?? MediaQuery.sizeOf(context).width >= 900;
    return Semantics(
      container: true,
      label: 'How this page works',
      child: Material(
        color: lb.c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: lb.c.border)),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: () {
                setState(() => _open = !open);
                widget.setPref?.call(key, !open);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: Lb.s2, vertical: 6),
                child: Row(children: [
                  Icon(Icons.help_outline, size: 20, color: lb.c.accent),
                  const SizedBox(width: Lb.s1),
                  Expanded(child: Text('How this page works', style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w600))),
                  Text(open ? 'Hide' : 'Show', style: tt.labelMedium?.copyWith(color: lb.c.textSecondary)),
                  Icon(open ? Icons.expand_less : Icons.expand_more, color: lb.c.textSecondary),
                ]),
              ),
            ),
            if (open)
              Padding(
                padding: const EdgeInsets.fromLTRB(Lb.s2, 0, Lb.s2, Lb.s2),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final (i, parts) in widget.steps.indexed)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Container(
                          width: 22,
                          height: 22,
                          margin: const EdgeInsets.only(right: 10, top: 1),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: lb.c.accent, shape: BoxShape.circle),
                          child: Text('${i + 1}', style: tt.labelSmall?.copyWith(color: lb.c.onFill, fontWeight: FontWeight.w600)),
                        ),
                        Expanded(
                          child: Text.rich(
                            TextSpan(children: [
                              for (final p in parts)
                                p is IconData
                                    ? WidgetSpan(alignment: PlaceholderAlignment.middle, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Icon(p, size: 18, color: lb.c.accent)))
                                    : TextSpan(text: '$p'),
                            ]),
                            style: tt.bodyMedium,
                          ),
                        ),
                      ]),
                    ),
                  if (widget.note != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(widget.note!, style: tt.bodySmall)),
                ]),
              ),
          ],
        ),
      ),
    );
  }
}
