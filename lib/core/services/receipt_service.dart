import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/formatters.dart';

/// Membuat gambar bukti pembayaran (kuitansi) secara lokal dan membagikannya.
class ReceiptService {
  ReceiptService._();

  static Future<File> generateReceiptImage({
    required String ispName,
    required String receiptNumber,
    required String customerName,
    required String customerNumber,
    required String packageName,
    required String periodLabel,
    required int amount,
    required DateTime paidAt,
    required String paymentMethod,
    Future<Directory> Function()? baseDirectoryProvider,
  }) async {
    const double width = 840;
    const double height = 1040;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, width, height));

    // Latar putih bersih
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, width, height),
      Paint()..color = const Color(0xFFFFFFFF),
    );

    // Strip aksen biru di bagian atas
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, width, 16),
      Paint()..color = AppColors.primary,
    );

    double y = 56;

    void drawText(
      String text, {
      double x = 56,
      double? maxWidth,
      double fontSize = 24,
      FontWeight fontWeight = FontWeight.w400,
      Color color = AppColors.textPrimary,
      TextAlign align = TextAlign.left,
    }) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: fontSize,
            fontWeight: fontWeight,
            color: color,
            height: 1.35,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: align,
      )..layout(maxWidth: maxWidth ?? (width - 112));
      painter.paint(canvas, Offset(x, y));
    }

    drawText(
      ispName,
      fontSize: 30,
      fontWeight: FontWeight.w700,
      color: AppColors.primary,
    );
    y += 42;
    drawText(
      'BUKTI PEMBAYARAN LAYANAN INTERNET',
      fontSize: 20,
      fontWeight: FontWeight.w600,
      color: AppColors.textSecondary,
    );
    y += 44;

    // Status LUNAS pill
    final badgeRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(56, y, 220, 48),
      const Radius.circular(24),
    );
    canvas.drawRRect(badgeRect, Paint()..color = AppColors.successBg);
    final badgePainter = TextPainter(
      text: const TextSpan(
        text: 'LUNAS TERVERIFIKASI',
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 16,
          fontWeight: FontWeight.w700,
          color: AppColors.success,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    badgePainter.paint(canvas, Offset(74, y + 13));
    y += 76;

    // Blok nominal utama
    final amountBox = RRect.fromRectAndRadius(
      Rect.fromLTWH(56, y, width - 112, 136),
      const Radius.circular(14),
    );
    canvas.drawRRect(amountBox, Paint()..color = AppColors.background);
    canvas.drawRRect(
      amountBox,
      Paint()
        ..color = AppColors.border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );

    final labelPainter = TextPainter(
      text: const TextSpan(
        text: 'Total Dibayar',
        style: TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 20,
          color: AppColors.textSecondary,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    labelPainter.paint(canvas, Offset(84, y + 24));

    final nominalPainter = TextPainter(
      text: TextSpan(
        text: AppFormatters.rupiah(amount),
        style: const TextStyle(
          fontFamily: AppTheme.fontFamily,
          fontSize: 44,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    nominalPainter.paint(canvas, Offset(84, y + 58));

    y += 174;

    // Rincian baris key-value
    final rows = <(String, String)>[
      ('Nomor Kuitansi', receiptNumber),
      ('Tanggal Verifikasi', AppFormatters.dateTime(paidAt)),
      ('Nama Pelanggan', customerName),
      ('Nomor Pelanggan', customerNumber),
      ('Paket Internet', packageName),
      ('Periode Tagihan', periodLabel),
      ('Metode Pembayaran', paymentMethod),
    ];

    final dividerPaint = Paint()
      ..color = AppColors.divider
      ..strokeWidth = 1.5;

    for (final (label, value) in rows) {
      final leftPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 21,
            color: AppColors.textSecondary,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: 300);

      final rightPainter = TextPainter(
        text: TextSpan(
          text: value,
          style: const TextStyle(
            fontFamily: AppTheme.fontFamily,
            fontSize: 21,
            fontWeight: FontWeight.w600,
            color: AppColors.textPrimary,
          ),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.right,
      )..layout(maxWidth: 400);

      leftPainter.paint(canvas, Offset(56, y));
      rightPainter.paint(canvas, Offset(width - 56 - rightPainter.width, y));

      final rowHeight =
          (leftPainter.height > rightPainter.height
                  ? leftPainter.height
                  : rightPainter.height) +
              24;
      y += rowHeight;
      canvas.drawLine(Offset(56, y - 10), Offset(width - 56, y - 10), dividerPaint);
    }

    y += 28;
    drawText(
      'Simpan bukti pembayaran ini sebagai arsip resmi Anda.\nDokumen dibuat secara otomatis oleh aplikasi NetBill.',
      fontSize: 18,
      color: AppColors.textMuted,
    );

    final picture = recorder.endRecording();
    final image = await picture.toImage(width.toInt(), height.toInt());
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    final pngBytes = byteData!.buffer.asUint8List();

    final baseDir =
        await (baseDirectoryProvider ?? getApplicationDocumentsDirectory)();
    final receiptsDir = Directory(p.join(baseDir.path, 'netbill_media', 'receipts'));
    if (!await receiptsDir.exists()) {
      await receiptsDir.create(recursive: true);
    }

    final safeNum = receiptNumber.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File(p.join(receiptsDir.path, 'kuitansi_$safeNum.png'));
    await file.writeAsBytes(pngBytes, flush: true);
    return file;
  }

  static Future<void> shareReceipt({
    required File receiptFile,
    required String periodLabel,
    required int amount,
  }) async {
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(receiptFile.path)],
        subject: 'Bukti Pembayaran Internet $periodLabel',
        text:
            'Bukti pembayaran internet NetBill periode $periodLabel sebesar ${AppFormatters.rupiah(amount)} (Lunas).',
      ),
    );
  }
}
