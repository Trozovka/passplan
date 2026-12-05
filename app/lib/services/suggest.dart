import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart' show appVersion;
import 'licence.dart';

/// The address for "Send by email instead", shown when the form cannot reach
/// the server. null = switched off.
// ignore: unnecessary_nullable_for_final_variable_declarations
const String? suggestEmail = 'hello@captainmunar.com';

/// Sends one suggestion to the PassPlan server. Returns null when it arrived,
/// otherwise a plain message for the user.
Future<String?> sendSuggestion(String text, {String email = '', http.Client? client, String serverUrl = licenceServerUrl}) async {
  final c = client ?? http.Client();
  try {
    final r = await c
        .post(
          Uri.parse('$serverUrl/api/suggest'),
          headers: {'content-type': 'application/json'},
          body: jsonEncode({
            'product': 'navbook',
            'text': text,
            'email': email.trim(),
            'version': appVersion,
            'platform': kIsWeb ? 'web' : Platform.operatingSystem,
            'pro': licence.premium,
          }),
        )
        .timeout(const Duration(seconds: 15));
    if (r.statusCode == 200) return null;
    try {
      return (jsonDecode(r.body) as Map)['message'] as String? ?? 'The server did not accept it.';
    } catch (_) {
      return 'The server did not accept it.';
    }
  } catch (_) {
    return 'No connection to the server.';
  } finally {
    if (client == null) c.close();
  }
}

/// The same text as an email in the user's own mail program, or null while
/// the email fallback is switched off.
Uri? suggestionMail(String text, {String? to = suggestEmail}) => to == null
    ? null
    : Uri(
      scheme: 'mailto',
      path: to,
      query: 'subject=${Uri.encodeComponent('PassPlan suggestion (v$appVersion)')}&body=${Uri.encodeComponent(text)}',
    );

/// Settings > Suggest an improvement.
Future<void> showSuggest(BuildContext context, {http.Client? client}) => showDialog<void>(
      context: context,
      builder: (_) => SuggestDialog(client: client),
    );

class SuggestDialog extends StatefulWidget {
  final http.Client? client;
  const SuggestDialog({super.key, this.client});
  @override
  State<SuggestDialog> createState() => _SuggestDialogState();
}

class _SuggestDialogState extends State<SuggestDialog> {
  final text = TextEditingController(), email = TextEditingController();
  bool busy = false, sent = false;
  String? error;

  @override
  void dispose() {
    text.dispose();
    email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (text.text.trim().length < 5) {
      setState(() => error = 'Please write a few words first.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    final problem = await sendSuggestion(text.text.trim(), email: email.text, client: widget.client);
    if (!mounted) return;
    setState(() {
      busy = false;
      sent = problem == null;
      error = problem;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    if (sent) {
      return AlertDialog(
        title: const Text('Thank you'),
        content: const Text('Your suggestion was sent. It is read by the author himself.'),
        actions: [FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close'))],
      );
    }
    return AlertDialog(
      title: const Text('Suggest an improvement'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('What should PassPlan do better? A missing calculation, a wrong figure, something hard to find.', style: tt.bodyMedium),
              const SizedBox(height: 12),
              TextField(
                controller: text,
                minLines: 5,
                maxLines: 10,
                maxLength: 4000,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Your suggestion', alignLabelWithHint: true),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Your email (optional, only if you want a reply)'),
              ),
              const SizedBox(height: 8),
              Text('Sent with it: the app name and version, Windows or Android, and whether Pro is active. No ship data, no position, no device identifier.', style: tt.bodySmall),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: tt.bodyMedium?.copyWith(color: Theme.of(context).colorScheme.error)),
                if (suggestEmail != null) ...[
                  const SizedBox(height: 4),
                  TextButton.icon(
                    onPressed: () => launchUrl(suggestionMail(text.text.trim())!),
                    icon: const Icon(Icons.mail_outline),
                    label: const Text('Send by email instead'),
                  ),
                ] else ...[
                  const SizedBox(height: 4),
                  Text('Your text is kept here. Try again when you have internet.', style: tt.bodySmall),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: busy ? null : _send, child: Text(busy ? 'Sending...' : 'Send')),
      ],
    );
  }
}
