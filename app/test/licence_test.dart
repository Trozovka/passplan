import 'dart:convert';
import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:navbook/services/licence.dart';

void main() {
  late SimpleKeyPair server; // stands in for the licence server's key
  late List<int> pub;
  final now = DateTime.utc(2027, 1, 1);
  int t(DateTime d) => d.millisecondsSinceEpoch ~/ 1000;

  setUpAll(() async {
    server = await Ed25519().newKeyPair();
    pub = (await server.extractPublicKey()).bytes;
  });

  Future<String> token(Map<String, Object?> p, {SimpleKeyPair? key}) async {
    final body = base64Url.encode(utf8.encode(jsonEncode(p))).replaceAll('=', '');
    final sig = await Ed25519().sign(utf8.encode(body), keyPair: key ?? server);
    return '$body.${base64Url.encode(sig.bytes).replaceAll('=', '')}';
  }

  Map<String, Object?> payload({String mid = 'pc1', String p = 'navbook', DateTime? exp}) =>
      {'v': 1,  'p': p, 'lid': 'x', 'plan': 'premium', 'mid': mid, 'pf': 'windows', 'iat': t(now), 'exp': t(exp ?? now.add(const Duration(days: 365)))};

  LicenceService svc({http.Client? client}) => LicenceService(publicKey: pub, machineId: () async => 'pc1', now: () => now, client: client);

  test('genuine token for this computer = Pro', () async {
    expect(await svc().check(await token(payload())), isNotNull);
  });
  test('token for another computer, another product, or forged = not Pro', () async {
    final s = svc();
    expect(await s.check(await token(payload(mid: 'pc2'))), isNull);
    expect(await s.check(await token(payload(p: 'loadbook'))), isNull);
    expect(await s.check(await token(payload(), key: await Ed25519().newKeyPair())), isNull); // a cracker's own key
    final good = await token(payload());
    final edited = '${base64Url.encode(utf8.encode(jsonEncode(payload(mid: 'pc1')..['plan'] = 'premium'))).replaceAll('=', '')}x.${good.split('.')[1]}';
    expect(await s.check(edited), isNull);
    expect(await s.check('rubbish'), isNull);
  });
  test('activation stores the token; expired token asks to renew', () async {
    final dir = await Directory.systemTemp.createTemp('lic');
    final good = await token(payload());
    final c = MockClient((r) async => http.Response(jsonEncode({'token': good}), 200));
    final s = svc(client: c);
    await s.load(file: File('${dir.path}/licence.json'));
    expect(s.premium, isFalse);
    await s.activate('LB-AAAAA-BBBBB-CCCCC-DDDDD');
    expect(s.premium, isTrue);
    final s2 = LicenceService(publicKey: pub, machineId: () async => 'pc1', now: () => now.add(const Duration(days: 400)), client: c);
    await s2.load(file: File('${dir.path}/licence.json'));
    expect(s2.premium, isFalse);
    expect(s2.state.problem, contains('renew'));
  });
  test('a signed licence pasted in (owner or support) works offline, and only on its own device', () async {
    final dir = await Directory.systemTemp.createTemp('lic');
    final s = svc(client: MockClient((r) async => throw Exception('no internet')));
    await s.load(file: File('${dir.path}/licence.json'));
    final tenYears = await token(payload(exp: now.add(const Duration(days: 3650))));
    await s.activate(tenYears); // the same box as a key: a long text with a dot is a licence
    expect(s.premium, isTrue);
    final other = svc();
    await other.load(file: File('${(await Directory.systemTemp.createTemp('lic')).path}/l.json'));
    expect(() => other.installToken('${tenYears}x'), throwsA(isA<LicenceFailure>()));
    final wrongDevice = await token(payload(mid: 'someone-else'));
    expect(() => other.installToken(wrongDevice), throwsA(isA<LicenceFailure>()));
    expect(other.premium, isFalse);
  });

  test('server refusal is shown in plain words', () async {
    final c = MockClient((r) async => http.Response(jsonEncode({'message': 'Already active on 2 computers.'}), 409));
    final s = svc(client: c);
    await s.load(file: File('${(await Directory.systemTemp.createTemp('lic')).path}/l.json'));
    expect(() => s.activate('LB-1'), throwsA(isA<LicenceFailure>().having((e) => e.message, 'm', contains('2 computers'))));
  });
}
