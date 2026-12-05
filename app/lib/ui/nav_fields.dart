import 'package:material_ui/material_ui.dart';

import 'components/components.dart';
import 'theme/lb_theme.dart';
import 'theme/tokens.dart';

// ------------------------------------------------------------ formatting

/// 50.235 -> 50°14.1'
String fmtDegMin(double deg, {int minDecimals = 1}) {
  final s = deg < 0 ? '-' : '';
  final a = deg.abs();
  var d = a.floor();
  var mi = (a - d) * 60;
  if (double.parse(mi.toStringAsFixed(minDecimals)) >= 60) {
    d += 1;
    mi = 0;
  }
  return "$s$d°${mi.toStringAsFixed(minDecimals).padLeft(minDecimals == 0 ? 2 : 3 + minDecimals, '0')}'";
}

String fmtLat(double lat) => '${fmtDegMin(lat.abs())} ${lat >= 0 ? 'N' : 'S'}';
String fmtLon(double lon) {
  final a = lon.abs();
  final txt = fmtDegMin(a);
  return '${a < 100 ? '0' : ''}${a < 10 ? '0' : ''}$txt ${lon >= 0 ? 'E' : 'W'}';
}

String fmtBearing(double b) => '${b.toStringAsFixed(1).padLeft(5, '0')}°';

String two(int n) => n.toString().padLeft(2, '0');
String fmtUtc(DateTime t) {
  final u = t.toUtc();
  return '${u.year}-${two(u.month)}-${two(u.day)} ${two(u.hour)}:${two(u.minute)}:${two(u.second)} UTC';
}

String fmtHours(double h) {
  final mins = (h * 60).round();
  if (mins >= 48 * 60) return '${mins ~/ 1440} d ${two((mins % 1440) ~/ 60)} h';
  return '${mins ~/ 60} h ${two(mins % 60)} min';
}

// ------------------------------------------------------------ latitude / longitude

/// Degrees + minutes + hemisphere, the way positions are written at sea.
class LatLonInput {
  final bool isLat;
  final deg = TextEditingController();
  final min = TextEditingController();
  final hemi = ValueNotifier<bool>(true); // true = N or E
  LatLonInput(this.isLat);

  Listenable get listenable => Listenable.merge([deg, min, hemi]);

  double? get value {
    final d = lbParse(deg.text), mi = lbParse(min.text.isEmpty ? '0' : min.text);
    if (d == null || mi == null) return null;
    if (d < 0 || mi < 0 || mi >= 60 || d != d.truncateToDouble()) return null;
    final v = d + mi / 60;
    if (v > (isLat ? 90 : 180)) return null;
    return hemi.value ? v : -v;
  }

  set value(double? v) {
    if (v == null) return;
    final a = v.abs();
    final d = a.floor();
    deg.text = '$d';
    min.text = ((a - d) * 60).toStringAsFixed(1);
    hemi.value = v >= 0;
  }

  Map<String, Object?> toJson() => {'d': deg.text, 'm': min.text, 'h': hemi.value};
  void load(Object? j) {
    if (j is! Map) return;
    deg.text = (j['d'] as String?) ?? '';
    min.text = (j['m'] as String?) ?? '';
    hemi.value = j['h'] != false;
  }

  void dispose() {
    deg.dispose();
    min.dispose();
    hemi.dispose();
  }
}

class LatLonField extends StatelessWidget {
  final String label;
  final LatLonInput input;
  const LatLonField(this.label, this.input, {super.key});

  @override
  Widget build(BuildContext context) {
    final lb = context.lb;
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: input.listenable,
      builder: (context, _) {
        final bad = input.deg.text.isNotEmpty && input.value == null;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text(label, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(minimumSize: const Size(56, 44), visualDensity: VisualDensity.compact),
              segments: [
                ButtonSegment(value: true, label: Text(input.isLat ? 'N' : 'E')),
                ButtonSegment(value: false, label: Text(input.isLat ? 'S' : 'W')),
              ],
              selected: {input.hemi.value},
              onSelectionChanged: (v) => input.hemi.value = v.first,
            ),
          ]),
          const SizedBox(height: Lb.s1),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: NumberField(label: 'Degrees', unit: '°', controller: input.deg)),
            const SizedBox(width: Lb.s2),
            Expanded(child: NumberField(label: 'Minutes', unit: "'", controller: input.min, required: false)),
          ]),
          if (bad) ...[
            const SizedBox(height: 4),
            StatusChip(LbStatus.error(input.isLat ? 'Latitude: 0 to 90°, minutes under 60.' : 'Longitude: 0 to 180°, minutes under 60.')),
          ],
          if (!bad && input.value != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(input.isLat ? fmtLat(input.value!) : fmtLon(input.value!), style: lbNum(tt.bodySmall?.copyWith(color: lb.c.textSecondary))),
            ),
        ]);
      },
    );
  }
}

// ------------------------------------------------------------ UTC date and time

class UtcInput {
  final date = ValueNotifier<DateTime>(DateTime.now().toUtc());
  final h = TextEditingController(), mi = TextEditingController(), s = TextEditingController();
  UtcInput() {
    setNow();
  }

  Listenable get listenable => Listenable.merge([date, h, mi, s]);

  void setNow() {
    final n = DateTime.now().toUtc();
    date.value = DateTime.utc(n.year, n.month, n.day);
    h.text = two(n.hour);
    mi.text = two(n.minute);
    s.text = two(n.second);
  }

  DateTime? get value {
    final hh = int.tryParse(h.text), mm = int.tryParse(mi.text), ss = int.tryParse(s.text.isEmpty ? '0' : s.text);
    if (hh == null || mm == null || ss == null || hh > 23 || mm > 59 || ss > 59 || hh < 0 || mm < 0 || ss < 0) return null;
    final d = date.value;
    return DateTime.utc(d.year, d.month, d.day, hh, mm, ss);
  }

  set value(DateTime? t) {
    if (t == null) return;
    final u = t.toUtc();
    date.value = DateTime.utc(u.year, u.month, u.day);
    h.text = two(u.hour);
    mi.text = two(u.minute);
    s.text = two(u.second);
  }

  Map<String, Object?> toJson() => {'t': value?.toIso8601String()};
  void load(Object? j) {
    if (j is Map && j['t'] is String) value = DateTime.tryParse(j['t'] as String);
  }

  void dispose() {
    date.dispose();
    h.dispose();
    mi.dispose();
    s.dispose();
  }
}

class UtcField extends StatelessWidget {
  final String label;
  final UtcInput input;
  final String note; // which clock this time is on
  final bool seconds; // false: hours and minutes only
  const UtcField(this.label, this.input, {super.key, this.note = 'Always UTC (GMT).', this.seconds = true});

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return ListenableBuilder(
      listenable: input.listenable,
      builder: (context, _) {
        final d = input.date.value;
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Expanded(child: Text(label, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600))),
            TextButton.icon(onPressed: input.setNow, icon: const Icon(Icons.schedule), label: const Text('Now')),
          ]),
          const SizedBox(height: Lb.s1),
          OutlinedButton.icon(
            onPressed: () async {
              final p = await showDatePicker(context: context, initialDate: d, firstDate: DateTime(1990), lastDate: DateTime(2100));
              if (p != null) input.date.value = DateTime.utc(p.year, p.month, p.day);
            },
            icon: const Icon(Icons.calendar_today_outlined),
            label: Text('${d.year}-${two(d.month)}-${two(d.day)}', style: lbNum(tt.titleMedium)),
          ),
          const SizedBox(height: Lb.s1),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(child: NumberField(label: 'Hours', unit: 'h', controller: input.h)),
            const SizedBox(width: Lb.s1),
            Expanded(child: NumberField(label: 'Min', unit: 'm', controller: input.mi)),
            if (seconds) ...[
              const SizedBox(width: Lb.s1),
              Expanded(child: NumberField(label: 'Sec', unit: 's', controller: input.s, required: false)),
            ],
          ]),
          if (input.value == null) ...[const SizedBox(height: 4), StatusChip(LbStatus.error(seconds ? 'Time: hours 0-23, minutes and seconds 0-59.' : 'Time: hours 0-23, minutes 0-59.'))],
          Padding(padding: const EdgeInsets.only(top: 4), child: Text(note, style: tt.bodySmall)),
        ]);
      },
    );
  }
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "1 Dec 2026" and "13:23" from a DateTime's own fields (no zone change).
String fmtDay(DateTime t) => '${t.day} ${_months[t.month - 1]} ${t.year}';
String fmtClock(DateTime t) => '${two(t.hour)}:${two(t.minute)}';
