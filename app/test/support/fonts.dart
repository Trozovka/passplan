import 'dart:io';

import 'package:flutter/services.dart';

/// Widget tests show text as boxes unless real fonts are loaded.
/// Loads the bundled IBM Plex files and the Material icon font.
Future<void> loadTestFonts() async {
  Future<void> load(String family, List<String> paths) async {
    final l = FontLoader(family);
    for (final p in paths) {
      final bytes = File(p).readAsBytesSync();
      l.addFont(Future.value(ByteData.view(bytes.buffer)));
    }
    await l.load();
  }

  const f = 'assets/fonts';
  await load('IBM Plex Sans', ['$f/IBMPlexSans-Regular.ttf', '$f/IBMPlexSans-Medium.ttf', '$f/IBMPlexSans-SemiBold.ttf']);
  await load('IBM Plex Mono', ['$f/IBMPlexMono-Regular.ttf', '$f/IBMPlexMono-Medium.ttf', '$f/IBMPlexMono-SemiBold.ttf']);
  final sdk = Platform.environment['FLUTTER_ROOT'] ?? '${Platform.environment['HOME']}/sdk/flutter';
  final icons = File('$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) await load('MaterialIcons', [icons.path]);
}
