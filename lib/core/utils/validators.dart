/// Validator input form dalam bahasa Indonesia yang jelas.
class AppValidators {
  AppValidators._();

  static String? requiredText(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    return null;
  }

  static String? phone(String? value) {
    final cleaned = (value ?? '').replaceAll(RegExp(r'[\s\-]'), '');
    if (cleaned.isEmpty) {
      return 'Nomor HP wajib diisi';
    }
    if (!RegExp(r'^(\+62|62|0)[0-9]{8,13}$').hasMatch(cleaned)) {
      return 'Format nomor HP tidak valid (contoh: 081234567890)';
    }
    return null;
  }

  static String? password(String? value, {int minLength = 6}) {
    if (value == null || value.isEmpty) {
      return 'Kata sandi wajib diisi';
    }
    if (value.length < minLength) {
      return 'Kata sandi minimal $minLength karakter';
    }
    return null;
  }

  static String? positiveInt(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    final parsed = int.tryParse(value.replaceAll(RegExp(r'[^0-9]'), ''));
    if (parsed == null || parsed <= 0) {
      return '$fieldName harus berupa angka lebih dari 0';
    }
    return null;
  }

  static String? nonNegativeInt(String? value, String fieldName) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldName wajib diisi';
    }
    final parsed = int.tryParse(value.replaceAll(RegExp(r'[^0-9]'), ''));
    if (parsed == null || parsed < 0) {
      return '$fieldName harus berupa angka 0 atau lebih';
    }
    return null;
  }

  static String normalizePhone(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('62')) {
      return '0${digits.substring(2)}';
    }
    return digits;
  }
}
