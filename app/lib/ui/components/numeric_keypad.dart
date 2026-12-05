import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/lb_theme.dart';
import '../theme/tokens.dart';
import 'number_field.dart';

/// Big on-screen keypad for gloves: 64 dp keys, decimal point, delete,
/// clear and Next. Types into the field that has focus (see KeypadScope).
class NumericKeypad extends StatelessWidget {
  final KeypadController controller;
  final VoidCallback? onNext;
  const NumericKeypad({super.key, required this.controller, this.onNext});

  void _type(String k) {
    final c = controller.active;
    if (c == null) return;
    final text = c.text;
    final sel = c.selection.isValid
        ? c.selection
        : TextSelection.collapsed(offset: text.length);
    String out;
    int at;
    switch (k) {
      case 'del':
        if (sel.isCollapsed) {
          if (sel.start == 0) return;
          out = text.replaceRange(sel.start - 1, sel.start, '');
          at = sel.start - 1;
        } else {
          out = text.replaceRange(sel.start, sel.end, '');
          at = sel.start;
        }
      case 'clear':
        out = '';
        at = 0;
      case '-':
        out = text.startsWith('-') ? text.substring(1) : '-$text';
        at = out.length;
      default:
        if (k == '.' && text.contains('.')) return;
        out = text.replaceRange(sel.start, sel.end, k);
        at = sel.start + k.length;
    }
    c.value = TextEditingValue(
      text: out,
      selection: TextSelection.collapsed(offset: at),
    );
    HapticFeedback.selectionClick();
  }

  @override
  Widget build(BuildContext context) {
    final lb = context.lb;
    final tt = Theme.of(context).textTheme;
    Widget key(
      String label, {
      String? value,
      IconData? icon,
      bool primary = false,
      String? tip,
    }) {
      final v = value ?? label;
      final style = primary
          ? FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(Lb.touchPrimary),
            )
          : OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(Lb.touchPrimary),
              foregroundColor: lb.c.text,
              backgroundColor: lb.c.surface,
            );
      final child = icon != null
          ? Icon(icon, size: 28)
          : Text(
              label,
              style: lbNum(
                tt.headlineMedium?.copyWith(
                  fontSize: lb.sizes.input - 2,
                  color: primary ? lb.c.onFill : lb.c.text,
                ),
              ),
            );
      final onTap = v == 'next'
          ? () {
              HapticFeedback.lightImpact(); // light tick: value confirmed
              onNext?.call();
            }
          : v == 'hide'
          ? () => FocusManager.instance.primaryFocus?.unfocus()
          : () => _type(v);
      final b = primary
          ? FilledButton(style: style, onPressed: onTap, child: child)
          : OutlinedButton(style: style, onPressed: onTap, child: child);
      return Expanded(
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: tip == null ? b : Tooltip(message: tip, child: b),
        ),
      );
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) => Container(
        decoration: BoxDecoration(
          color: lb.c.background,
          border: Border(top: BorderSide(color: lb.c.border)),
        ),
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  key('7'),
                  key('8'),
                  key('9'),
                  key(
                    '',
                    value: 'del',
                    icon: Icons.backspace_outlined,
                    tip: 'Delete',
                  ),
                ],
              ),
              Row(
                children: [
                  key('4'),
                  key('5'),
                  key('6'),
                  key('C', value: 'clear', tip: 'Clear'),
                ],
              ),
              Row(
                children: [
                  key('1'),
                  key('2'),
                  key('3'),
                  controller.allowNegative
                      ? key('+/-', value: '-', tip: 'Plus or minus')
                      : key(
                          '',
                          value: 'hide',
                          icon: Icons.keyboard_hide_outlined,
                          tip: 'Hide keypad',
                        ),
                ],
              ),
              Row(
                children: [
                  key('.', tip: 'Decimal point'),
                  key('0'),
                  Expanded(
                    flex: 2,
                    child: Row(
                      children: [key('Next', value: 'next', primary: true)],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
