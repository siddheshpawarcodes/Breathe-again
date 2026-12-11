import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens the phone's dialer or messages app. Nothing is sent by this app:
/// the call or text is made by the user, in the phone's own apps.
class Contact {
  static String _clean(String n) => n.replaceAll(RegExp(r'[^0-9+]'), '');

  static Future<void> call(BuildContext context, String number) async {
    final ok = await _launch(Uri(scheme: 'tel', path: _clean(number)));
    if (!ok && context.mounted) _fail(context);
  }

  static Future<void> message(BuildContext context, String number, {String? body}) async {
    final ok = await _launch(Uri(scheme: 'sms', path: _clean(number), queryParameters: body == null ? null : {'body': body}));
    if (!ok && context.mounted) _fail(context);
  }

  static Future<bool> _launch(Uri u) async {
    try {
      return await launchUrl(u);
    } catch (_) {
      return false;
    }
  }

  static void _fail(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open the phone app on this device.')));
  }
}
