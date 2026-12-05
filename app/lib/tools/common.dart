import 'package:material_ui/material_ui.dart';

import '../ui/theme/tokens.dart';

Widget twoUp(Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: a),
      const SizedBox(width: Lb.s2),
      Expanded(child: b),
    ]);

const gap = SizedBox(height: Lb.s2);

/// A short message with an Undo button, for a delete done by one click.
void undoToast(BuildContext context, String msg, VoidCallback undo) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 8), action: SnackBarAction(label: 'Undo', onPressed: undo)));
