import 'package:url_launcher/url_launcher.dart';

/// Layanan untuk membuka percakapan WhatsApp admin.
class WhatsAppService {
  WhatsAppService._();

  static String formatForWhatsApp(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    if (digits.startsWith('0')) {
      return '62${digits.substring(1)}';
    }
    if (digits.startsWith('62')) {
      return digits;
    }
    return '62$digits';
  }

  static Future<bool> openChat({
    required String phoneNumber,
    required String message,
  }) async {
    final formatted = formatForWhatsApp(phoneNumber);
    if (formatted.isEmpty) return false;

    final uri = Uri.parse(
      'https://wa.me/$formatted?text=${Uri.encodeComponent(message)}',
    );
    if (await canLaunchUrl(uri)) {
      return launchUrl(uri, mode: LaunchMode.externalApplication);
    }
    return launchUrl(uri, mode: LaunchMode.platformDefault);
  }
}
