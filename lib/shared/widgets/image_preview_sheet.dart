import 'dart:io';
import 'package:flutter/material.dart';
import 'package:netbill/core/themes/app_theme.dart';

/// Menampilkan pratinjau gambar lokal secara penuh dengan zoom.
void showLocalImagePreview(
  BuildContext context, {
  required String imagePath,
  String title = 'Pratinjau Gambar',
}) {
  final file = File(imagePath);
  if (!file.existsSync()) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('File gambar tidak ditemukan di perangkat.')),
    );
    return;
  }

  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(
            title,
            style: const TextStyle(
              fontFamily: AppTheme.fontFamily,
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          shape: const Border(),
        ),
        body: Center(
          child: InteractiveViewer(
            minScale: 0.8,
            maxScale: 4.0,
            child: Image.file(file, fit: BoxFit.contain),
          ),
        ),
      ),
    ),
  );
}
