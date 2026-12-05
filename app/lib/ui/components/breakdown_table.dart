import 'package:material_ui/material_ui.dart';

import '../theme/lb_theme.dart';
import '../theme/tokens.dart';

@immutable
class BreakdownRow {
  final String label;
  final String value; // already formatted, decimals as the rules say
  final String unit;
  final bool strong; // totals
  final bool heading; // a group heading, no value
  const BreakdownRow(this.label, this.value, this.unit, {this.strong = false})
    : heading = false;
  const BreakdownRow.heading(this.label)
    : value = '',
      unit = '',
      strong = false,
      heading = true;
}

/// Step-by-step working, line by line against the surveyor's sheet.
/// Numbers right-aligned in tabular figures, units in their own column so the
/// decimals line up.
class BreakdownTable extends StatefulWidget {
  final String title;
  final List<BreakdownRow> rows;
  final bool initiallyOpen;
  const BreakdownTable({
    super.key,
    this.title = 'Step-by-step working',
    required this.rows,
    this.initiallyOpen = false,
  });
  @override
  State<BreakdownTable> createState() => _BreakdownTableState();
}

class _BreakdownTableState extends State<BreakdownTable> {
  late bool open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final lb = context.lb;
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(Lb.radiusInput),
          onTap: () => setState(() => open = !open),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Lb.touch),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: tt.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  open ? 'Hide' : 'Show',
                  style: tt.labelLarge?.copyWith(color: lb.c.accent),
                ),
                AnimatedRotation(
                  turns: open ? 0.5 : 0,
                  duration: Lb.motion,
                  curve: Lb.motionCurve,
                  child: Icon(Icons.expand_more, color: lb.c.accent),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : Lb.motion,
          curve: Lb.motionCurve,
          alignment: Alignment.topCenter,
          child: !open
              ? const SizedBox(width: double.infinity)
              : Column(
                  children: [
                    for (var i = 0; i < widget.rows.length; i++)
                      _row(context, widget.rows[i], i),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _row(BuildContext context, BreakdownRow r, int i) {
    final lb = context.lb;
    final tt = Theme.of(context).textTheme;
    if (r.heading) {
      return Padding(
        padding: EdgeInsets.only(top: i == 0 ? Lb.s1 : Lb.s2, bottom: 4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            r.label.toUpperCase(),
            style: tt.labelMedium?.copyWith(
              color: lb.c.textSecondary,
              letterSpacing: 1,
            ),
          ),
        ),
      );
    }
    final style = r.strong
        ? tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)
        : tt.bodyMedium;
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: lb.c.border)),
      ),
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              r.label,
              style: style?.copyWith(
                color: r.strong ? lb.c.text : lb.c.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: Lb.s2),
  Flexible(child: Text(r.value, style: lbNum(style), textAlign: TextAlign.right)), // long values wrap
          SizedBox(
            width: 56,
            child: Text(
              ' ${r.unit}',
              style: tt.labelMedium?.copyWith(color: lb.c.textSecondary),
            ),
          ),
        ],
      ),
    );
  }
}
