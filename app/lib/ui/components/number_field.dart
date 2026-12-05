import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/lb_theme.dart';
import '../theme/tokens.dart';
import 'status_chip.dart';

/// Parse what the officer typed. Comma or point as decimal. Empty = null,
/// never zero.
double? lbParse(String s) {
  final t = s.trim().replaceAll(',', '.');
  return t.isEmpty ? null : double.tryParse(t);
}

/// Tells number fields below it to use the on-screen keypad (phones) instead
/// of the small system keyboard. The screen shows the NumericKeypad bound to
/// [active].
class KeypadScope extends InheritedNotifier<KeypadController> {
  const KeypadScope({
    super.key,
    required KeypadController controller,
    required super.child,
  }) : super(notifier: controller);
  static KeypadController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<KeypadScope>()?.notifier;
}

class KeypadController extends ChangeNotifier {
  TextEditingController? active;
  bool allowNegative = false;
  void attach(TextEditingController c, {required bool allowNegative}) {
    active = c;
    this.allowNegative = allowNegative;
    notifyListeners();
  }

  void detach(TextEditingController c) {
    if (active == c) {
      active = null;
      notifyListeners();
    }
  }
}

/// A big number box: label above, large value, unit inside, inline status
/// below. Empty or bad input is shown as an error, never taken as zero.
class NumberField extends StatefulWidget {
  final String label;
  final String unit;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final bool allowNegative;
  final bool required;
  final String? hint;
  final LbStatus? status;
  final ValueChanged<String>? onChanged;
  final bool compact; // smaller value text, for tables of inputs
  const NumberField({
    super.key,
    required this.label,
    required this.unit,
    required this.controller,
    this.focusNode,
    this.allowNegative = false,
    this.required = true,
    this.hint,
    this.status,
    this.onChanged,
    this.compact = false,
  });

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final FocusNode _focus = widget.focusNode ?? FocusNode();
  KeypadController? _keypad;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _keypad = KeypadScope.maybeOf(context);
  }

  void _onFocus() {
    if (_keypad == null) return;
    if (_focus.hasFocus) {
      _keypad!.attach(widget.controller, allowNegative: widget.allowNegative);
    } else {
      _keypad!.detach(widget.controller);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocus);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  String? _validate(String? v) {
    final d = lbParse(v ?? '');
    if ((v ?? '').trim().isEmpty) {
      return widget.required
          ? 'Please enter ${widget.label.toLowerCase()}'
          : null;
    }
    if (d == null) return 'Numbers only';
    if (!widget.allowNegative && d < 0) return 'Cannot be negative';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final lb = context.lb;
    final tt = Theme.of(context).textTheme;
    final valueStyle = widget.compact
        ? lbNum(tt.titleMedium)
        : tt.headlineMedium;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          widget.label,
          style: tt.labelMedium?.copyWith(color: lb.c.textSecondary),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: widget.controller,
          focusNode: _focus,
          textAlign: TextAlign.right,
          style: valueStyle,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: _validate,
          onChanged: widget.onChanged,
          textInputAction: TextInputAction.next,
          // Phones: our own big keypad. Windows: the real keyboard.
          keyboardType: _keypad != null
              ? TextInputType.none
              : TextInputType.numberWithOptions(
                  decimal: true,
                  signed: widget.allowNegative,
                ),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              RegExp(widget.allowNegative ? r'[-0-9.,]' : r'[0-9.,]'),
            ),
          ],
          decoration: InputDecoration(
            hintText: widget.hint,
            suffixText: widget.unit,
            suffixStyle: tt.labelMedium?.copyWith(color: lb.c.textSecondary),
            contentPadding: EdgeInsets.symmetric(
              horizontal: Lb.s2,
              vertical: widget.compact ? 12 : Lb.s2,
            ),
          ),
        ),
        if (widget.status != null) ...[
          const SizedBox(height: Lb.s1),
          StatusChip(widget.status!),
        ],
      ],
    );
  }
}
