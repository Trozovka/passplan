import 'package:material_ui/material_ui.dart';

import '../theme/lb_theme.dart';

enum LbStatusKind { ok, check, error, note }

/// A status is never colour alone: icon + word + plain text.
@immutable
class LbStatus {
  final LbStatusKind kind;
  final String text;
  const LbStatus(this.kind, this.text);
  const LbStatus.ok(this.text) : kind = LbStatusKind.ok;
  const LbStatus.check(this.text) : kind = LbStatusKind.check;
  const LbStatus.error(this.text) : kind = LbStatusKind.error;
  const LbStatus.note(this.text) : kind = LbStatusKind.note;
}

/// Inline status line shown right under a field or a result. Never a pop-up.
class StatusChip extends StatelessWidget {
  final LbStatus status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.lb.c;
    final tt = Theme.of(context).textTheme;
    final (icon, word, color) = switch (status.kind) {
      LbStatusKind.ok => (Icons.check_circle_outline, 'OK', c.success),
      LbStatusKind.check => (Icons.warning_amber_rounded, 'Check', c.warning),
      LbStatusKind.error => (Icons.error_outline, 'Error', c.error),
      LbStatusKind.note => (Icons.info_outline, 'Note', c.textSecondary),
    };
    return Semantics(
      label: '$word: ${status.text}',
      child: ExcludeSemantics(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 8),
            Text(word, style: tt.titleSmall?.copyWith(color: color)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                status.text,
                style: tt.bodySmall?.copyWith(color: c.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Small rounded brass "Pro" tag. Decoration only, never a pop-up.
class ProTag extends StatelessWidget {
  const ProTag({super.key});
  @override
  Widget build(BuildContext context) {
    final c = context.lb.c;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: c.brass),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        'Pro',
        style: Theme.of(context).textTheme.labelMedium
            ?.copyWith(color: c.brass),
      ),
    );
  }
}
