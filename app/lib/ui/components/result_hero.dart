import 'package:material_ui/material_ui.dart';

import '../theme/lb_theme.dart';
import '../theme/tokens.dart';
import 'status_chip.dart';

/// The answer, biggest number on the screen, unit beside it.
class ResultHero extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final String? caption;
  final LbStatus? status;
  const ResultHero({
    super.key,
    required this.label,
    required this.value,
    required this.unit,
    this.caption,
    this.status,
  });

  @override
  Widget build(BuildContext context) {
    final lb = context.lb;
    final tt = Theme.of(context).textTheme;
    return Semantics(
      label: '$label $value $unit',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: tt.labelMedium?.copyWith(color: lb.c.textSecondary),
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.end,
            spacing: Lb.s1,
            children: [
              Text(value, style: tt.displaySmall),
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text(
                  unit,
                  style: tt.titleLarge?.copyWith(
                    color: lb.c.textSecondary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          if (caption != null) Text(caption!, style: tt.bodySmall),
          if (status != null) ...[
            const SizedBox(height: Lb.s1),
            StatusChip(status!),
          ],
        ],
      ),
    );
  }
}

/// Thousands separator for big figures: 28546.8 -> 28,546.8
String lbThousands(double v, int decimals) {
  final s = v.abs().toStringAsFixed(decimals);
  final parts = s.split('.');
  final whole = parts[0].replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );
  return '${v < 0 ? '-' : ''}$whole${parts.length > 1 ? '.${parts[1]}' : ''}';
}
