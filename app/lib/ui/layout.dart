import 'package:material_ui/material_ui.dart';

import 'theme/tokens.dart';

enum LbForm { phone, tablet, desktop }

LbForm lbFormOf(double width) => width < Lb.phoneMax
    ? LbForm.phone
    : (width <= Lb.tabletMax ? LbForm.tablet : LbForm.desktop);

extension LbFormContext on BuildContext {
  LbForm get form => lbFormOf(MediaQuery.sizeOf(this).width);
}

/// "28 Nov, 14:20" without extra packages.
String lbWhen(DateTime t) {
  const mon = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.day} ${mon[t.month - 1]}, ${two(t.hour)}:${two(t.minute)}';
}
