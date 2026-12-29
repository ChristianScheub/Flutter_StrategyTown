// "Report a problem" without a server of our own: an email the player sends, to the address the legal notice names.
import 'package:flutter/foundation.dart' show TargetPlatform, debugPrint, defaultTargetPlatform, kIsWeb, visibleForTesting;
import 'package:url_launcher/url_launcher.dart';

import 'os_version.dart';

/// The contact address of the legal notice and the privacy policy (test/about/report_page_test.dart holds it to them).
const supportAddress = 'christian.developer.app@gmail.com';

/// The system the game runs on, e.g. "Web (iOS)" or "Android UP1A.231005.007".
String platformName() {
  final system = switch (defaultTargetPlatform) {
    TargetPlatform.android => 'Android',
    TargetPlatform.iOS => 'iOS',
    TargetPlatform.macOS => 'macOS',
    TargetPlatform.windows => 'Windows',
    TargetPlatform.linux => 'Linux',
    TargetPlatform.fuchsia => 'Fuchsia',
  };
  return kIsWeb ? 'Web ($system)' : '$system $osVersion'.trim();
}

/// A `mailto:` link with everything filled in: spaces as %20 (a "+" would stay a "+" in the mail), line breaks as the
/// mail wants them.
Uri problemMail({required String subject, required String body}) {
  String part(String text) => Uri.encodeComponent(text.replaceAll('\n', '\r\n'));
  return Uri.parse('mailto:$supportAddress?subject=${part(subject)}&body=${part(body)}');
}

/// Opens the mail app (in place of the real one in a test).
@visibleForTesting
Future<bool> Function(Uri) launchMail = (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

/// False if there is no app for it.
Future<bool> openMail(Uri uri) async {
  try {
    return await launchMail(uri);
  } catch (e) {
    debugPrint('Error opening the mail app: $e');
    return false;
  }
}
