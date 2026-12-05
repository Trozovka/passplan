import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

/// One-click update check. The website publishes a small version file;
/// Android users are sent to the Play Store listing, Windows users to the
/// download page. The web version is always current, so it never asks.
const updateFeedUrl = 'https://captainmunar.com/passplan/version.json';
const playStoreUrl = 'https://play.google.com/store/apps/details?id=com.trozovka.passplan';
const downloadPageUrl = 'https://captainmunar.com/passplan/#download';

class UpdateInfo {
  final String latest;
  final String notes;
  final String? windowsUrl;
  const UpdateInfo(this.latest, this.notes, this.windowsUrl);
}

/// -1, 0, 1 like compareTo, for versions such as 1.2.10 (numbers only).
int compareVersions(String a, String b) {
  List<int> p(String v) => v.split(RegExp(r'[.+-]')).take(3).map((x) => int.tryParse(x) ?? 0).toList()
    ..addAll(List.filled(3, 0));
  final x = p(a), y = p(b);
  for (var i = 0; i < 3; i++) {
    if (x[i] != y[i]) return x[i] < y[i] ? -1 : 1;
  }
  return 0;
}

UpdateInfo parseFeed(String body) {
  final j = jsonDecode(body) as Map<String, dynamic>;
  return UpdateInfo(j['latest'] as String, (j['notes'] as String?) ?? '', j['windows'] as String?);
}

Future<UpdateInfo> fetchUpdateInfo({http.Client? client}) async {
  final c = client ?? http.Client();
  try {
    final r = await c.get(Uri.parse(updateFeedUrl)).timeout(const Duration(seconds: 10));
    if (r.statusCode != 200) throw Exception('The update page answered ${r.statusCode}.');
    return parseFeed(r.body);
  } finally {
    if (client == null) c.close();
  }
}

bool get isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

Future<void> openUpdate(UpdateInfo info) async {
  final url = isAndroid ? playStoreUrl : (info.windowsUrl ?? downloadPageUrl);
  await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
}
