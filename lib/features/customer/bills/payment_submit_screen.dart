import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/services/local_image_storage.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/billing_repository.dart';
import 'package:netbill/data/repositories/settings_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/shared/widgets/confirm_dialog.dart';
import 'package:netbill/shared/widgets/image_preview_sheet.dart';
import 'package:netbill/shared/widgets/info_row.dart';
import 'package:netbill/shared/widgets/state_views.dart';

class PaymentSubmitScreen extends StatefulWidget {
  const PaymentSubmitScreen({super.key, required this.invoiceDetails});

  final InvoiceWithDetails invoiceDetails;

  @override
  State<PaymentSubmitScreen> createState() => _PaymentSubmitScreenState();
}

class _PaymentSubmitScreenState extends State<PaymentSubmitScreen> {
  final _picker = ImagePicker();
  final _imageStorage = LocalImageStorage();

  bool _loading = true;
  bool _submitting = false;
  String? _error;

  List<PaymentMethod> _methods = [];
  int? _selectedMethodId;
  File? _pickedImage;

  @override
  void initState() {
    super.initState();
    _loadPaymentMethods();
  }

  Future<void> _loadPaymentMethods() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<SettingsRepository>();
      final methods = await repo.getPaymentMethods(onlyActive: true);
      if (!mounted) return;
      setState(() {
        _methods = methods;
        if (methods.isNotEmpty) {
          _selectedMethodId = methods.first.id;
        }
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

  PaymentMethod? get _selectedMethod {
    for (final m in _methods) {
      if (m.id == _selectedMethodId) return m;
    }
    return null;
  }

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$label disalin: $text')),
    );
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      final xfile = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1600,
      );
      if (xfile == null || !mounted) return;
      final file = File(xfile.path);
      final bytes = await file.length();
      if (bytes > LocalImageStorage.maxFileSizeBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ukuran gambar maksimal 5 MB.')),
        );
        return;
      }
      setState(() => _pickedImage = file);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memilih gambar: $e')),
      );
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_pickedImage == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Silakan unggah foto bukti pembayaran terlebih dahulu.'),
        ),
      );
      return;
    }

    final invoice = widget.invoiceDetails.invoice;
    final method = _selectedMethod;

    final confirmed = await showConfirmDialog(
      context,
      title: 'Kirim bukti pembayaran?',
      message:
          'Pastikan nominal transfer sesuai (${AppFormatters.rupiah(invoice.amount)}) dan foto bukti terlihat jelas. Status tagihan akan berubah menjadi Menunggu verifikasi.',
      confirmLabel: 'Kirim bukti',
    );
    if (!confirmed || !mounted) return;

    setState(() => _submitting = true);
    try {
      final savedPath = await _imageStorage.saveImage(
        sourceFile: _pickedImage!,
        category: 'payment_proofs',
      );

      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      final billingRepo = context.read<BillingRepository>();
      await billingRepo.submitPaymentProof(
        requestingUserId: auth.user!.id,
        invoiceId: invoice.id,
        proofPath: savedPath,
        paymentMethodName: method?.nama ?? 'Transfer Bank / QRIS',
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bukti pembayaran terkirim. Menunggu verifikasi admin.',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengirim bukti: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final invoice = widget.invoiceDetails.invoice;

    return Scaffold(
      appBar: AppBar(title: const Text('Bayar Tagihan')),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _loadPaymentMethods)
              : ListView(
                  padding: const EdgeInsets.all(AppSpacing.screen),
                  children: [
                    // Ringkasan nominal
                    SurfaceSection(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tagihan ${AppFormatters.periodLabel(invoice.periode)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            AppFormatters.rupiah(invoice.amount),
                            style: Theme.of(context).textTheme.displaySmall,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Transfer tepat sesuai nominal agar verifikasi lebih cepat.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.screen),

                    // Tujuan pembayaran (Rekening / QRIS admin)
                    Text(
                      '1. Pilih tujuan transfer atau QRIS',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),

                    if (_methods.isEmpty)
                      SurfaceSection(
                        child: Text(
                          'Admin belum menambahkan rekening atau QRIS. Hubungi admin melalui WhatsApp untuk informasi pembayaran.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      )
                    else
                      SurfaceSection(
                        padding: EdgeInsets.zero,
                        child: ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _methods.length,
                          separatorBuilder: (_, _) => const Divider(),
                          itemBuilder: (context, index) {
                            final method = _methods[index];
                            final selected = method.id == _selectedMethodId;
                            final hasQrisImage = method.gambarQris != null &&
                                File(method.gambarQris!).existsSync();

                            return InkWell(
                              onTap: () =>
                                  setState(() => _selectedMethodId = method.id),
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.screen),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          selected
                                              ? Icons.radio_button_checked
                                              : Icons.radio_button_off,
                                          color: selected
                                              ? AppColors.primary
                                              : AppColors.textMuted,
                                          size: 20,
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        Expanded(
                                          child: Text(
                                            method.nama,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall,
                                          ),
                                        ),
                                        Text(
                                          method.tipe == PaymentMethodType.qris
                                              ? 'QRIS'
                                              : 'Transfer Bank',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium,
                                        ),
                                      ],
                                    ),
                                    if (method.nomorRekening != null &&
                                        method.nomorRekening!.isNotEmpty) ...[
                                      const SizedBox(height: AppSpacing.sm),
                                      Padding(
                                        padding: const EdgeInsets.only(left: 28),
                                        child: Row(
                                          children: [
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  SelectableText(
                                                    method.nomorRekening!,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .titleMedium
                                                        ?.copyWith(
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                  ),
                                                  if (method.atasNama != null &&
                                                      method.atasNama!
                                                          .isNotEmpty)
                                                    Text(
                                                      'a.n. ${method.atasNama!}',
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodySmall,
                                                    ),
                                                ],
                                              ),
                                            ),
                                            OutlinedButton.icon(
                                              onPressed: () => _copyText(
                                                method.nomorRekening!,
                                                'Nomor rekening',
                                              ),
                                              icon: const Icon(
                                                Icons.copy_rounded,
                                                size: 16,
                                              ),
                                              label: const Text('Salin'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    if (hasQrisImage) ...[
                                      const SizedBox(height: AppSpacing.md),
                                      Padding(
                                        padding: const EdgeInsets.only(left: 28),
                                        child: GestureDetector(
                                          onTap: () => showLocalImagePreview(
                                            context,
                                            imagePath: method.gambarQris!,
                                            title: method.nama,
                                          ),
                                          child: ClipRRect(
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.button,
                                            ),
                                            child: Image.file(
                                              File(method.gambarQris!),
                                              height: 180,
                                              fit: BoxFit.contain,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                    const SizedBox(height: AppSpacing.lg),

                    // Unggah bukti pembayaran
                    Text(
                      '2. Unggah foto bukti pembayaran',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SurfaceSection(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_pickedImage != null) ...[
                            GestureDetector(
                              onTap: () => showLocalImagePreview(
                                context,
                                imagePath: _pickedImage!.path,
                                title: 'Pratinjau Bukti Pembayaran',
                              ),
                              child: ClipRRect(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.button),
                                child: Image.file(
                                  _pickedImage!,
                                  height: 220,
                                  width: double.infinity,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ] else ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.xl,
                                horizontal: AppSpacing.screen,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.button),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Column(
                                children: [
                                  const Icon(
                                    Icons.upload_file_outlined,
                                    size: 36,
                                    color: AppColors.textMuted,
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Text(
                                    'Foto struk transfer atau tangkapan layar m-banking',
                                    textAlign: TextAlign.center,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                          ],
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _submitting
                                      ? null
                                      : () => _pickImage(ImageSource.gallery),
                                  icon: const Icon(
                                    Icons.photo_library_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Dari galeri'),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.sm),
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: _submitting
                                      ? null
                                      : () => _pickImage(ImageSource.camera),
                                  icon: const Icon(
                                    Icons.camera_alt_outlined,
                                    size: 18,
                                  ),
                                  label: const Text('Ambil foto'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    FilledButton(
                      onPressed: (_submitting || _pickedImage == null)
                          ? null
                          : _submit,
                      child: _submitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Kirim bukti'),
                    ),
                    const SizedBox(height: AppSpacing.lg),
                  ],
                ),
    );
  }
}
