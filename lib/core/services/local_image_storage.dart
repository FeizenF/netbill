import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Mengelola penyimpanan gambar secara lokal di direktori privat aplikasi.
/// Database SQLite hanya menyimpan path file, bukan binary gambar.
class LocalImageStorage {
  LocalImageStorage({Future<Directory> Function()? baseDirectoryProvider})
      : _baseDirectoryProvider =
            baseDirectoryProvider ?? getApplicationDocumentsDirectory;

  final Future<Directory> Function() _baseDirectoryProvider;

  static const Set<String> allowedExtensions = {'.jpg', '.jpeg', '.png', '.webp'};
  static const int maxFileSizeBytes = 5 * 1024 * 1024; // 5 MB

  /// Memvalidasi file gambar dan menyalinnya ke folder privat aplikasi.
  Future<String> saveImage({
    required File sourceFile,
    required String category,
  }) async {
    if (!await sourceFile.exists()) {
      throw const FormatException('File gambar tidak ditemukan.');
    }

    final ext = p.extension(sourceFile.path).toLowerCase();
    if (!allowedExtensions.contains(ext)) {
      throw const FormatException(
        'Format file tidak didukung. Gunakan gambar JPG, PNG, atau WEBP.',
      );
    }

    final length = await sourceFile.length();
    if (length <= 0) {
      throw const FormatException('File gambar kosong atau rusak.');
    }
    if (length > maxFileSizeBytes) {
      throw const FormatException('Ukuran gambar maksimal 5 MB.');
    }

    final baseDir = await _baseDirectoryProvider();
    final targetDir = Directory(p.join(baseDir.path, 'netbill_media', category));
    if (!await targetDir.exists()) {
      await targetDir.create(recursive: true);
    }

    final timestamp = DateTime.now().microsecondsSinceEpoch;
    final safeCategory = category.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '');
    final targetPath = p.join(targetDir.path, '${safeCategory}_$timestamp$ext');
    final copied = await sourceFile.copy(targetPath);
    return copied.path;
  }

  /// Mengecek apakah file gambar masih ada di perangkat.
  Future<bool> exists(String? path) async {
    if (path == null || path.isEmpty) return false;
    return File(path).exists();
  }

  /// Menghapus file gambar lokal jika tidak lagi dipakai.
  Future<void> deleteIfExists(String? path) async {
    if (path == null || path.isEmpty) return;
    final file = File(path);
    if (await file.exists()) {
      await file.delete();
    }
  }
}
