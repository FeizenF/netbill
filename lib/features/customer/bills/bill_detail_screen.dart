import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/services/receipt_service.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/billing_repository.dart';
import 'package:netbill/data/repositories/settings_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/features/customer/bills/payment_submit_screen.dart';
import 'package:netbill/shared/widgets/image_preview_sheet.dart';
import 'package:netbill/shared/widgets/info_row.dart';
import 'package:netbill/shared/widgets/state_views.dart';
import 'package:netbill/shared/widgets/status_badge.dart';

class BillDetailScreen extends StatefulWidget {
  const BillDetailScreen({super.key, required this.invoiceId});

  final int invoiceId;

  @override
  State<BillDetailScreen> createState() => _BillDetailScreenState();
}

class _BillDetailScreenState extends State<BillDetailScreen> {
  bool _loading = true;
  bool _sharingReceipt = false;
  String? _error;

  InvoiceWithDetails? _details;
  List<Payment> _payments = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthProvider>();
      final user = auth.user;
      if (user == null) {
        throw const FormatException('Sesi pengguna tidak tersedia.');
      }

      final repo = context.read<BillingRepository>();
      final (details, payments) = await repo.getInvoiceDetail(
        requestingUserId: user.id,
        requestingRole: user.role,
        invoiceId: widget.invoiceId,
      );
      if (!mounted) return;
      setState(() {
        _details = details;
        _payments = payments;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _goToPayment() async {
    final details = _details;
    if (details == null) return;
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PaymentSubmitScreen(invoiceDetails: details),
      ),
    );
    if (submitted == true) {
      _loadData();
    }
  }

  Future<void> _generateAndShareReceipt({bool previewOnly = false}) async {
    final details = _details;
    if (details == null || _sharingReceipt) return;

    setState(() => _sharingReceipt = true);
    try {
      final settings = await context.read<SettingsRepository>().getSettings();
      Payment? approved;
      for (final p in _payments) {
        if (p.status == PaymentStatus.approved) {
          approved = p;
          break;
        }
      }

      final invoice = details.invoice;
      final periodLabel = AppFormatters.periodLabel(invoice.periode);
      final receiptNumber =
          'NB-${invoice.periode.replaceAll('-', '')}-${invoice.id.toString().padLeft(4, '0')}';

      final file = await ReceiptService.generateReceiptImage(
        ispName: settings.namaIsp,
        receiptNumber: receiptNumber,
        customerName: details.customer.nama,
        customerNumber: details.customer.nomorPelanggan,
        packageName: details.package != null
            ? '${details.package!.nama} (${details.package!.kecepatan})'
            : 'Layanan Internet',
        periodLabel: periodLabel,
        amount: invoice.amount,
        paidAt: approved?.verifiedAt ?? invoice.updatedAt,
        paymentMethod: approved?.paymentMethodName ?? 'Transfer / QRIS',
      );

      if (!mounted) return;
      if (previewOnly) {
        showLocalImagePreview(
          context,
          imagePath: file.path,
          title: 'Bukti Pembayaran $periodLabel',
        );
      } else {
        await ReceiptService.shareReceipt(
          receiptFile: file,
          periodLabel: periodLabel,
          amount: invoice.amount,
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuat bukti bayar: $e')),
      );
    } finally {
      if (mounted) setState(() => _sharingReceipt = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Detail Tagihan')),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _loadData)
              : _buildContent(context),
    );
  }

  Widget _buildContent(BuildContext context) {
    final details = _details!;
    final invoice = details.invoice;
    final canPay = invoice.status == InvoiceStatus.unpaid ||
        invoice.status == InvoiceStatus.rejected;

    Payment? latestRejected;
    for (final p in _payments) {
      if (p.status == PaymentStatus.rejected) {
        latestRejected = p;
        break;
      }
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.screen),
        children: [
          // Blok ringkasan tagihan
          SurfaceSection(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Periode ${AppFormatters.periodLabel(invoice.periode)}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    StatusBadge.invoice(invoice.status),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    AppFormatters.rupiah(invoice.amount),
                    style: Theme.of(context).textTheme.displaySmall,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                const Divider(),
                InfoRow(
                  label: 'Paket internet',
                  value: details.package != null
                      ? '${details.package!.nama} (${details.package!.kecepatan})'
                      : '-',
                ),
                const Divider(),
                InfoRow(
                  label: 'Tanggal jatuh tempo',
                  value: AppFormatters.date(invoice.dueDate),
                ),
                const Divider(),
                InfoRow(
                  label: 'Nomor pelanggan',
                  value: details.customer.nomorPelanggan,
                ),
                const Divider(),
                InfoRow(
                  label: 'Tanggal terbit',
                  value: AppFormatters.date(invoice.createdAt),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppSpacing.screen),

          // Pesan status khusus sesuai kondisi tagihan
          if (invoice.status == InvoiceStatus.rejected) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.screen),
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(
                  color: AppColors.error.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppColors.error,
                        size: 20,
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        'Bukti pembayaran ditolak',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: AppColors.error,
                            ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    latestRejected?.verificationReason ??
                        'Bukti transfer tidak sesuai. Mohon unggah ulang foto bukti yang jelas.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppColors.textPrimary,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.screen),
          ],

          if (invoice.status == InvoiceStatus.pendingVerification) ...[
            Container(
              padding: const EdgeInsets.all(AppSpacing.screen),
              decoration: BoxDecoration(
                color: AppColors.pendingBg,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(
                  color: AppColors.pending.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.schedule_rounded,
                    color: AppColors.pending,
                    size: 20,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'Bukti pembayaran Anda sudah diterima dan sedang diperiksa oleh admin. Status akan berubah otomatis setelah diverifikasi.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.screen),
          ],

          // Aksi utama
          if (canPay)
            FilledButton(
              onPressed: _goToPayment,
              child: Text(
                invoice.status == InvoiceStatus.rejected
                    ? 'Unggah ulang bukti pembayaran'
                    : 'Bayar tagihan',
              ),
            ),

          if (invoice.status == InvoiceStatus.paid) ...[
            FilledButton.icon(
              onPressed: _sharingReceipt
                  ? null
                  : () => _generateAndShareReceipt(previewOnly: false),
              icon: _sharingReceipt
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.share_outlined, size: 18),
              label: const Text('Bagikan bukti bayar'),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: _sharingReceipt
                  ? null
                  : () => _generateAndShareReceipt(previewOnly: true),
              icon: const Icon(Icons.receipt_outlined, size: 18),
              label: const Text('Lihat kuitansi'),
            ),
          ],

          const SizedBox(height: AppSpacing.lg),

          // Riwayat pengiriman bukti pembayaran pada tagihan ini
          Text(
            'Riwayat pembayaran tagihan ini',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: AppSpacing.sm),
          if (_payments.isEmpty)
            SurfaceSection(
              child: Text(
                'Belum ada bukti pembayaran yang dikirim untuk tagihan ini.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            )
          else
            SurfaceSection(
              padding: EdgeInsets.zero,
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _payments.length,
                separatorBuilder: (_, _) => const Divider(),
                itemBuilder: (context, index) {
                  final pay = _payments[index];
                  final hasImage =
                      pay.proofPath != null && File(pay.proofPath!).existsSync();
                  return Padding(
                    padding: const EdgeInsets.all(AppSpacing.screen),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                AppFormatters.dateTime(pay.createdAt),
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                            ),
                            StatusBadge.payment(pay.status, compact: true),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${AppFormatters.rupiah(pay.amount)}'
                          '${pay.paymentMethodName != null ? " • ${pay.paymentMethodName}" : ""}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        if (pay.verifiedAt != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Diverifikasi ${AppFormatters.dateTime(pay.verifiedAt!)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                        if (pay.verificationReason != null &&
                            pay.verificationReason!.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            'Catatan admin: ${pay.verificationReason!}',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: AppColors.error,
                                    ),
                          ),
                        ],
                        if (hasImage) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              onPressed: () => showLocalImagePreview(
                                context,
                                imagePath: pay.proofPath!,
                                title: 'Foto Bukti Pembayaran',
                              ),
                              icon: const Icon(Icons.image_outlined, size: 18),
                              label: const Text('Lihat foto bukti'),
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),
          const SizedBox(height: AppSpacing.lg),
        ],
      ),
    );
  }
}
