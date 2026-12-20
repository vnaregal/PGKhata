import 'package:url_launcher/url_launcher.dart';

abstract class MessageLauncher {
  /// L-7: externalNonBrowserApplication returns false when no WhatsApp app is
  /// installed, instead of silently opening the browser.
  Future<bool> openWhatsApp(Uri waMeUri);
  Future<bool> openSms(Uri smsUri);
  Future<bool> openUrl(Uri uri);
  Future<bool> dial(String phone10);
}

class UrlMessageLauncher implements MessageLauncher {
  const UrlMessageLauncher();

  Future<bool> _safe(Future<bool> Function() f) async {
    try {
      return await f();
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> openWhatsApp(Uri waMeUri) =>
      _safe(() => launchUrl(waMeUri, mode: LaunchMode.externalNonBrowserApplication));

  @override
  Future<bool> openSms(Uri smsUri) => _safe(() => launchUrl(smsUri, mode: LaunchMode.externalApplication));

  @override
  Future<bool> openUrl(Uri uri) => _safe(() => launchUrl(uri, mode: LaunchMode.externalApplication));

  @override
  Future<bool> dial(String phone10) => _safe(() => launchUrl(Uri.parse('tel:+91$phone10')));
}
