import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:navbook/services/suggest.dart';

void main() {
  test('the suggestion carries the app, version and platform, and nothing else about the user', () async {
    late Map<String, dynamic> got;
    final c = MockClient((r) async {
      expect(r.url.path, '/api/suggest');
      got = jsonDecode(r.body) as Map<String, dynamic>;
      return http.Response('{"ok":true}', 200);
    });
    expect(await sendSuggestion('Add list correction', email: ' mate@ship.example ', client: c), isNull);
    expect(got['product'], 'navbook');
    expect(got['text'], 'Add list correction');
    expect(got['email'], 'mate@ship.example');
    expect(got.keys.toSet(), {'product', 'text', 'email', 'version', 'platform', 'pro'});
  });
  test('server refusal and no connection give plain messages', () async {
    expect(await sendSuggestion('x' * 10, client: MockClient((_) async => http.Response('{"message":"Try again later."}', 429))), 'Try again later.');
    expect(await sendSuggestion('x' * 10, client: MockClient((_) async => throw Exception('offline'))), 'No connection to the server.');
  });
  test('email fallback: opens the user\'s own mail to the author with the text', () {
    expect(suggestEmail, isNotNull);
    final u = suggestionMail('Please add & fix')!;
    expect(u.scheme, 'mailto');
    expect(u.path, suggestEmail);
    expect(u.query, contains('Please%20add%20%26%20fix'));
    expect(u.query, contains('PassPlan'));
    expect(suggestionMail('x', to: null), isNull); // switched off = no link
  });
  testWidgets('dialog: too short is refused, a failed one keeps the text and offers email, a sent one says thank you', (tester) async {
    var fail = true;
    final c = MockClient((_) async => fail ? throw Exception('offline') : http.Response('{"ok":true}', 200));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: SuggestDialog(client: c))));
    await tester.tap(find.text('Send'));
    await tester.pump();
    expect(find.text('Please write a few words first.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Please add a list correction.');
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('No connection to the server.'), findsOneWidget);
    expect(find.text('Send by email instead'), findsOneWidget);
    expect(find.text('Please add a list correction.'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.text('Thank you'), findsOneWidget);
  });
}
