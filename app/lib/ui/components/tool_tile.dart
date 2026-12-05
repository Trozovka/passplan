import 'package:material_ui/material_ui.dart';

import '../theme/lb_theme.dart';
import '../theme/tokens.dart';
import 'status_chip.dart';

/// A large tile on Home: 32 dp icon, title, one-line status, Pro tag in the
/// corner. When dimmed it stays readable, says why, and a tap explains more.
class ToolTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String status;
  final bool pro;
  final bool enabled;
  final VoidCallback? onTap;
  const ToolTile({
    super.key,
    required this.icon,
    required this.title,
    required this.status,
    this.pro = false,
    this.enabled = true,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final lb = context.lb;
    final tt = Theme.of(context).textTheme;
    final fg = enabled ? lb.c.text : lb.c.disabled;
    return Semantics(
      button: true,
      enabled: enabled,
      label: '$title. $status${pro ? '. Pro' : ''}',
      child: ExcludeSemantics(
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap:
                onTap, // a dimmed tile can still be tapped to see what it needs
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: 128,
                minWidth: double.infinity,
              ),
              child: Padding(
                padding: const EdgeInsets.all(Lb.cardPad),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          icon,
                          size: 32,
                          color: enabled ? lb.c.accent : lb.c.disabled,
                        ),
                        const Spacer(),
                        if (pro) const ProTag(),
                      ],
                    ),
                    const SizedBox(height: Lb.s2),
                    Text(
                      title,
                      style: tt.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: fg,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      status,
                      style: tt.bodySmall?.copyWith(
                        color: enabled ? lb.c.textSecondary : lb.c.disabled,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tiles in rows of [columns]; each row as tall as its tallest tile, so long
/// titles or 140 % text never get cut off.
class TileGrid extends StatelessWidget {
  final int columns;
  final List<Widget> children;
  const TileGrid({super.key, required this.columns, required this.children});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final cells = <Widget>[];
      for (var j = 0; j < columns; j++) {
        if (j > 0) cells.add(const SizedBox(width: Lb.s2));
        final k = i + j;
        cells.add(
          Expanded(child: k < children.length ? children[k] : const SizedBox()),
        );
      }
      if (rows.isNotEmpty) rows.add(const SizedBox(height: Lb.s2));
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: cells,
          ),
        ),
      );
    }
    return Column(mainAxisSize: MainAxisSize.min, children: rows);
  }
}
