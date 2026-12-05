import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Licence check. A licence token is signed by the PassPlan server with a
/// private key that never leaves the server; the app only holds the public
/// key below, so it can check a token offline but can never make one.
/// The token names this device (a one-way hash of the machine id), so a
/// copied token does not work on another computer.
const licencePublicKeyB64 = 'e9qP8NODvKc8pb-RaEyNjFFYFtS0jVrDdNUdArBSK8c';
const licenceServerUrl = 'https://loadbook-licence.vercel.app';
const buyUrl = 'https://captainmunar.com/passplan/#buy';
const product = 'navbook';

class LicenceState {
  final bool premium;
  final String? keyHint; // last 5 characters, for display
  final DateTime? renewBy;
  final String? problem;
  const LicenceState({this.premium = false, this.keyHint, this.renewBy, this.problem});
}

class LicenceService extends ChangeNotifier {
  final List<int> publicKey;
  final String serverUrl;
  final http.Client _http;
  final Future<String> Function() machineId;
  final DateTime Function() now;
  File? _file;
  String? _key, _token;
  LicenceState state = const LicenceState();

  LicenceService({
    List<int>? publicKey,
    this.serverUrl = licenceServerUrl,
    http.Client? client,
    Future<String> Function()? machineId,
    DateTime Function()? now,
  })  : publicKey = publicKey ?? base64Url.decode(base64Url.normalize(licencePublicKeyB64)),
        _http = client ?? http.Client(),
        machineId = machineId ?? deviceHash,
        now = now ?? DateTime.now;

  bool get premium => state.premium;

  /// Tests only: pretend Pro is (not) active.
  @visibleForTesting
  void debugSetPremium(bool on) {
    state = LicenceState(premium: on);
    notifyListeners();
  }

  Future<void> load({File? file}) async {
    _file = file ?? File('${(await getApplicationSupportDirectory()).path}${Platform.pathSeparator}licence.json');
    try {
      final j = jsonDecode(await _file!.readAsString()) as Map<String, dynamic>;
      _key = j['key'] as String?;
      _token = j['token'] as String?;
    } catch (_) {}
    await _evaluate();
    // Renew quietly in the background when online; nothing breaks if offline.
    if (_token != null) unawaited(renewIfDue());
  }

  /// Checks the token: genuine signature, this product, this device, not expired.
  Future<Map<String, dynamic>?> check(String? token) async {
    if (token == null) return null;
    final parts = token.split('.');
    if (parts.length != 2) return null;
    try {
      final body = utf8.encode(parts[0]);
      final sig = base64Url.decode(base64Url.normalize(parts[1]));
      final ok = await Ed25519().verify(body, signature: Signature(sig, publicKey: SimplePublicKey(publicKey, type: KeyPairType.ed25519)));
      if (!ok) return null;
      final p = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[0])))) as Map<String, dynamic>;
      if (p['p'] != product || p['plan'] != 'premium') return null;
      if (p['mid'] != await machineId()) return null;
      return p;
    } catch (_) {
      return null;
    }
  }

  Future<void> _evaluate() async {
    final p = await check(_token);
    if (p == null) {
      state = LicenceState(problem: _token == null ? null : 'This licence does not belong to this computer. Activate it again.');
    } else {
      final exp = DateTime.fromMillisecondsSinceEpoch((p['exp'] as int) * 1000);
      final hint = _key == null || _key!.length < 5 ? null : _key!.substring(_key!.length - 5);
      state = now().isBefore(exp)
          ? LicenceState(premium: true, keyHint: hint, renewBy: exp)
          : LicenceState(keyHint: hint, problem: 'Connect to the internet once to renew your licence (no charge).');
    }
    notifyListeners();
  }

  Future<void> _save() async {
    await _file?.writeAsString(jsonEncode({'key': _key, 'token': _token}), flush: true);
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, Object?> body) async {
    final r = await _http
        .post(Uri.parse('$serverUrl$path'), headers: {'content-type': 'application/json'}, body: jsonEncode(body))
        .timeout(const Duration(seconds: 20));
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    if (r.statusCode != 200) throw LicenceFailure(j['message'] as String? ?? 'Server answered ${r.statusCode}');
    return j;
  }

  /// A ready-signed licence for this device, pasted in (the owner's own
  /// licence, or one sent by support). It is checked like any other: genuine
  /// signature, this product, this device. Works without the server.
  Future<void> installToken(String token) async {
    final t = token.replaceAll(RegExp(r'\s+'), '');
    if (await check(t) == null) throw LicenceFailure('This licence is not for this device, or it is not genuine.');
    _key = null;
    _token = t;
    await _save();
    await _evaluate();
  }

  /// Enter the key from the purchase email or thank-you page.
  Future<void> activate(String key) async {
    final k = key.trim();
    if (k.length > 120 && k.contains('.')) return installToken(k); // a signed licence, not a key
    final j = await _post('/api/activate', {'key': key.trim(), 'mid': await machineId(), 'platform': 'windows', 'product': product});
    _key = key.trim().toUpperCase();
    _token = j['token'] as String;
    await _save();
    await _evaluate();
  }

  /// Monthly while online; the token itself lasts a year.
  Future<void> renewIfDue() async {
    final p = await check(_token);
    if (p == null || _key == null) return;
    final iat = DateTime.fromMillisecondsSinceEpoch((p['iat'] as int) * 1000);
    if (now().difference(iat).inDays < 30) return;
    try {
      final j = await _post('/api/renew', {'token': _token, 'key': _key});
      _token = j['token'] as String;
      await _save();
    } on LicenceFailure catch (e) {
      // Refunded or released elsewhere: the server says so and Pro ends.
      if (e.message.contains('no longer active') || e.message.contains('released')) {
        _token = null;
        await _save();
      }
    } catch (_) {
      // offline: try again next time
    }
    await _evaluate();
  }

  /// Free this computer's seat so the licence can be used on another one.
  Future<void> release() async {
    if (_key != null) await _post('/api/release', {'key': _key, 'mid': await machineId(), 'platform': 'windows'});
    _token = null;
    _key = null;
    await _save();
    await _evaluate();
  }
}

class LicenceFailure implements Exception {
  final String message;
  LicenceFailure(this.message);
  @override
  String toString() => message;
}

/// SHA-256 of the machine id with a PassPlan prefix: stable for this computer,
/// meaningless anywhere else, and the raw id never leaves the device.
Future<String> deviceHash() async {
  String raw = '';
  try {
    if (Platform.isWindows) {
      final r = await Process.run('reg', ['query', r'HKLM\SOFTWARE\Microsoft\Cryptography', '/v', 'MachineGuid']);
      raw = RegExp(r'MachineGuid\s+REG_SZ\s+(\S+)').firstMatch('${r.stdout}')?.group(1) ?? '';
    } else if (Platform.isLinux) {
      raw = (await File('/etc/machine-id').readAsString()).trim();
    } else if (Platform.isAndroid) {
      raw = await const MethodChannel('com.trozovka/device').invokeMethod<String>('androidId') ?? '';
    }
  } catch (_) {}
  final h = await Sha256().hash(utf8.encode('navbook|$raw'));
  return h.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

/// One instance for the app.
final licence = LicenceService();

/// The name shown in the app: "PassPlan Pro" once Pro is active.
String get appName => licence.premium ? 'PassPlan Pro' : 'PassPlan';

/// Windows: puts the name in the window's title bar too.
void syncWindowTitle() {
  if (kIsWeb || !Platform.isWindows) return;
  const MethodChannel('com.trozovka/window').invokeMethod<void>('setTitle', appName).then((_) {}, onError: (_) {});
}

/// The app was called Navbook before. Windows keeps app data in a folder named
/// after the app, so the first start under the new name copies the old data
/// (ships or plans, settings, licence) across. The old folder is left alone.
Future<void> migrateOldData({Directory? newDir}) async {
  if (kIsWeb || !Platform.isWindows) return;
  try {
    final now = newDir ?? await getApplicationSupportDirectory();
    final before = Directory('${now.parent.path}${Platform.pathSeparator}Navbook');
    if (!await before.exists() || await File('${now.path}${Platform.pathSeparator}settings.json').exists()) return;
    await for (final e in before.list(recursive: true)) {
      final to = '${now.path}${e.path.substring(before.path.length)}';
      if (e is Directory) {
        await Directory(to).create(recursive: true);
      } else if (e is File && !await File(to).exists()) {
        await File(to).parent.create(recursive: true);
        await e.copy(to);
      }
    }
  } catch (_) {
    // nothing to bring over, or no access: start fresh
  }
}
