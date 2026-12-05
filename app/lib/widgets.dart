import 'package:material_ui/material_ui.dart';

import 'ui/components/number_field.dart';
import 'ui/theme/tokens.dart';

/// A labelled number box for forms (big value, unit shown, never empty = 0).
class NumField extends StatelessWidget {
  final String label;
  final String unit;
  final TextEditingController controller;
  final String? hint;
  final bool allowNegative;
  const NumField(
    this.label,
    this.unit,
    this.controller, {
    super.key,
    this.hint,
    this.allowNegative = false,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: Lb.s1),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        NumberField(
          label: label,
          unit: unit,
          controller: controller,
          allowNegative: allowNegative,
        ),
        if (hint != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(hint!, style: Theme.of(context).textTheme.bodySmall),
          ),
      ],
    ),
  );
}

double numOf(TextEditingController c) => lbParse(c.text)!;

void toast(BuildContext context, String msg) => ScaffoldMessenger.of(context)
    .showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 2)),
    );

/// Page body: full width on phones; on tablets and Windows a wide working
/// area (up to [maxWidth]) with generous side margins, not a phone column.
class LbPage extends StatelessWidget {
  final List<Widget> children;
  final double maxWidth;
  const LbPage({super.key, required this.children, this.maxWidth = 1200});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final pad = box.maxWidth < Lb.phoneMax ? Lb.s2 : Lb.s3;
      return ListView(
        padding: EdgeInsets.symmetric(
          horizontal: box.maxWidth > maxWidth + 2 * pad
              ? (box.maxWidth - maxWidth) / 2
              : pad,
          vertical: pad,
        ),
        children: children,
      );
    },
  );
}

/// Two widgets side by side when there is room, stacked on phones.
class TwoUp extends StatelessWidget {
  final Widget left, right;
  const TwoUp(this.left, this.right, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => box.maxWidth >= 840
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: left),
              const SizedBox(width: Lb.s3),
              Expanded(child: right),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              left,
              const SizedBox(height: Lb.s2),
              right,
            ],
          ),
  );
}
