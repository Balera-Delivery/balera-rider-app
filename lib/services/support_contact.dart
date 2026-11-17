import '../l10n/app_strings.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'delivery_service.dart';

/// The support / dispatch phone number riders call for help.
/// It comes from the server (Admin → Settings → General → Contact Phone Number),
/// so it is never a made-up number.
class SupportContact {
  static String get phone => DeliveryService().riderProfile.supportPhone.trim();

  /// Text shown under "Dispatch" titles.
  static String get label => phone.isNotEmpty ? '$phone • Balera support' : tr('supportNotSet');

  static Future<void> call(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (phone.isEmpty) {
      messenger?.showSnackBar(SnackBar(
        content: Text(tr('supportMissing')),
      ));
      return;
    }
    final uri = Uri.parse('tel:${phone.replaceAll(RegExp(r'[^0-9+]'), '')}');
    try {
      final ok = await launchUrl(uri);
      if (!ok) throw Exception('no dialer');
    } catch (_) {
      messenger?.showSnackBar(SnackBar(content: Text('Could not open the phone app. Call $phone')));
    }
  }
}
