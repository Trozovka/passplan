import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

bool get _desktop => !kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS);

/// Lets the officer pick a file and returns its text (null if cancelled).
Future<String?> pickText(String label, List<String> extensions) async {
  final f = await openFile(acceptedTypeGroups: [XTypeGroup(label: label, extensions: extensions)]);
  return f?.readAsString();
}

/// Saves a file. On Windows a Save dialog opens; on the phone the file goes to
/// PassPlan's documents folder. Returns where it was saved (null if cancelled).
Future<String?> saveFile(String suggestedName, List<int> bytes) async {
  if (_desktop) {
    final loc = await getSaveLocation(suggestedName: suggestedName);
    if (loc == null) return null;
    await File(loc.path).writeAsBytes(bytes, flush: true);
    return loc.path;
  }
  final dir = await getApplicationDocumentsDirectory();
  final f = File('${dir.path}${Platform.pathSeparator}$suggestedName');
  await f.writeAsBytes(Uint8List.fromList(bytes), flush: true);
  return f.path;
}

String safeName(String s) => s.trim().isEmpty ? 'route' : s.trim().replaceAll(RegExp(r'[^A-Za-z0-9 _\-]+'), '_');

/// Where OpenCPN is usually installed on Windows.
const openCpnUsualPaths = [
  r'C:\Program Files (x86)\OpenCPN\opencpn.exe',
  r'C:\Program Files\OpenCPN\opencpn.exe',
  r'D:\OpenCPN\opencpn.exe',
];

/// How OpenCPN is asked to take a route file. Tested on OpenCPN 5.14:
///  - `opencpn --remote --open=<file>` hands the file to a running OpenCPN;
///  - the file name must have no spaces (OpenCPN's command breaks on them);
///  - starting OpenCPN with the file on its command line crashes it, so that
///    way is never used: OpenCPN is started plain first, then handed the file.
List<String> openCpnArgs(String gpxPath) => ['--remote', '--open=$gpxPath'];

/// A file name OpenCPN's open command accepts: letters, digits, _ and - only.
String openCpnFileName(String routeName) {
  final n = routeName.trim().replaceAll(RegExp(r'[^A-Za-z0-9_\-]+'), '_').replaceAll(RegExp(r'^_+|_+$'), '');
  return '${n.isEmpty ? 'route' : n}.gpx';
}

Future<bool> _openCpnRunning() async {
  try {
    final r = await Process.run('tasklist', ['/FI', 'IMAGENAME eq opencpn.exe', '/NH']);
    return '${r.stdout}'.toLowerCase().contains('opencpn.exe');
  } catch (_) {
    return false;
  }
}

/// A folder for the GPX whose path has no spaces (the Documents folder of a
/// user called "John Munar" would not do).
Future<Directory> _gpxFolder() async {
  final docs = await getApplicationDocumentsDirectory();
  var dir = Directory('${docs.path}${Platform.pathSeparator}PassPlan');
  if (dir.path.contains(' ') && Platform.isWindows) dir = Directory(r'C:\Users\Public\Documents\PassPlan');
  await dir.create(recursive: true);
  return dir;
}

/// Saves the route as GPX and, on Windows with OpenCPN installed, hands it to
/// OpenCPN (starting OpenCPN first if it is closed, and waiting until it is
/// ready). [exePath] is where the officer said OpenCPN is, when it is not in a
/// usual place.
Future<({String path, bool opened})> sendToOpenCpn(String name, String gpx, {String? exePath}) async {
  final dir = await _gpxFolder();
  final f = File('${dir.path}${Platform.pathSeparator}${openCpnFileName(name)}');
  await f.writeAsString(gpx, flush: true);
  if (!kIsWeb && Platform.isWindows) {
    for (final exe in [?exePath, ...openCpnUsualPaths]) {
      if (!await File(exe).exists()) continue;
      if (!await _openCpnRunning()) await Process.start(exe, const [], mode: ProcessStartMode.detached);
      // OpenCPN needs some seconds after starting before it answers.
      for (var i = 0; i < 30; i++) {
        final r = await Process.run(exe, openCpnArgs(f.path));
        if (r.exitCode == 0) return (path: f.path, opened: true);
        await Future<void>.delayed(const Duration(seconds: 3));
      }
      return (path: f.path, opened: false);
    }
  }
  return (path: f.path, opened: false);
}

/// Lets the officer point at opencpn.exe once.
Future<String?> pickOpenCpn() async {
  final f = await openFile(acceptedTypeGroups: [const XTypeGroup(label: 'OpenCPN program', extensions: ['exe'])]);
  return f?.path;
}
