import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shares [text] through WhatsApp, falling back to copying it to the clipboard
/// when WhatsApp can't be opened (e.g. desktop without the app).
Future<void> shareText(BuildContext context, String text) async {
  final messenger = ScaffoldMessenger.of(context);
  final uri = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
  try {
    final launched = await launchUrl(uri, mode: LaunchMode.platformDefault);
    if (!launched) throw Exception('Could not open WhatsApp');
  } catch (_) {
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(
      const SnackBar(content: Text('Could not open WhatsApp, so the text was copied instead.')),
    );
  }
}
