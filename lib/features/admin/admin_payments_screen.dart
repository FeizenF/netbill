import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/billing_repository.dart';
import 'package:netbill/data/repositories/settings_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/shared/widgets/confirm_dialog.dart';
import 'package:netbill/shared/widgets/dialog_controller_scope.dart';
import 'package:netbill/shared/widgets/image_preview_sheet.dart';
import 'package:netbill/shared/widgets/state_views.dart';
import 'package:netbill/shared/widgets/status_badge.dart';

class AdminPaymentsScreen extends StatefulWidget {
  const AdminPaymentsScreen({super.key});

  @override
  State<AdminPaymentsScreen> createState() => _AdminPaymentsScreenState();
}

class _AdminPaymentsScreenState extends State<AdminPaymentsScreen> {
  bool _loading = true;
  String? _error;
  int? _statusFilter = PaymentStatus.pending;
  List<PaymentWithDetails> _payments = [];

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
      final list = await context.read<BillingRepository>().getAllPayments(
            requestingRole: auth.user!.role,
            statusFilter: _statusFilter,
          );
      if (!mounted) return;
      setState(() {
        _payments = list;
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

  Future<void> _approve(PaymentWithDetails item) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Setujui pembayaran?',
      message:
          'Pembayaran ${item.customer.nama} sebesar ${AppFormatters.rupiah(item.payment.amount)} untuk periode ${AppFormatters.periodLabel(item.invoice.periode)} akan ditandai LUNAS.',
      confirmLabel: 'Setujui',
    );
    if (!confirmed || !mounted) return;

    try {
      final auth = context.read<AuthProvider>();
      await context.read<BillingRepository>().verifyPayment(
            adminUserId: auth.user!.id,
            requestingRole: auth.user!.role,
            paymentId: item.payment.id,
            approve: true,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pembayaran disetujui dan tagihan lunas.')),
      );
      _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal menyetujui: $e')),
      );
    }
  }

  Future<void> _reject(PaymentWithDetails item) async {
    final settings = await context.read<SettingsRepository>().getSettings();
    if (!mounted) return;

    final formKey = GlobalKey<FormState>();
    final reasonCtrl =
        TextEditingController(text: settings.alasanPenolakanDefault);

    final rejected = await showDialog<bool>(
      context: context,
      builder: (_) => DialogControllerScope(
        controllers: [reasonCtrl],
        builder: (ctx) => AlertDialog(
        title: const Text('Tolak bukti pembayaran'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: reasonCtrl,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Alasan penolakan (wajib)',
              hintText: 'Jelaskan mengapa bukti ditolak agar pelanggan paham',
            ),
            validator: (v) =>
                AppValidators.requiredText(v, 'Alasan penolakan'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                final auth = context.read<AuthProvider>();
                await context.read<BillingRepository>().verifyPayment(
                      adminUserId: auth.user!.id,
                      requestingRole: auth.user!.role,
                      paymentId: item.payment.id,
                      approve: false,
                      reason: reasonCtrl.text,
                    );
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              } catch (e) {
                if (ctx.mounted) {
                  ScaffoldMessenger.of(ctx).showSnackBar(
                    SnackBar(content: Text(e.toString())),
                  );
                }
              }
            },
            child: const Text('Tolak bukti'),
          ),
        ],
      ),
      ),
    );

    if (rejected == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pembayaran ditolak dan alasan dikirim ke pelanggan.'),
        ),
      );
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Verifikasi Pembayaran')),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                _filterChip('Menunggu', PaymentStatus.pending),
                const SizedBox(width: 8),
                _filterChip('Disetujui', PaymentStatus.approved),
                const SizedBox(width: 8),
                _filterChip('Ditolak', PaymentStatus.rejected),
                const SizedBox(width: 8),
                _filterChip('Semua', null),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: _loading
                ? const LoadingView()
                : _error != null
                    ? ErrorStateView(message: _error!, onRetry: _loadData)
                    : _payments.isEmpty
                        ? const EmptyStateView(
                            icon: Icons.fact_check_outlined,
                            title: 'Tidak ada data pembayaran',
                          )
                        : RefreshIndicator(
                            onRefresh: _loadData,
                            child: ListView.separated(
                              itemCount: _payments.length,
                              separatorBuilder: (_, _) => const Divider(),
                              itemBuilder: (context, index) {
                                final item = _payments[index];
                                final pay = item.payment;
                                final hasPhoto = pay.proofPath != null &&
                                    File(pay.proofPath!).existsSync();

                                return Padding(
                                  padding: const EdgeInsets.all(16),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              '${item.customer.nama} (${item.customer.nomorPelanggan})',
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleSmall,
                                            ),
                                          ),
                                          StatusBadge.payment(
                                            pay.status,
                                            compact: true,
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Periode ${AppFormatters.periodLabel(item.invoice.periode)} • ${AppFormatters.rupiah(pay.amount)}',
                                      ),
                                      Text(
                                        'Dikirim ${AppFormatters.dateTime(pay.createdAt)}'
                                        '${pay.paymentMethodName != null ? " • ${pay.paymentMethodName}" : ""}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                      if (pay.verificationReason != null &&
                                          pay.verificationReason!.isNotEmpty)
                                        Padding(
                                          padding:
                                              const EdgeInsets.only(top: 4),
                                          child: Text(
                                            'Alasan ditolak: ${pay.verificationReason!}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall
                                                ?.copyWith(
                                                  color: AppColors.error,
                                                ),
                                          ),
                                        ),
                                      const SizedBox(height: 10),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          if (hasPhoto)
                                            OutlinedButton.icon(
                                              onPressed: () =>
                                                  showLocalImagePreview(
                                                context,
                                                imagePath: pay.proofPath!,
                                                title:
                                                    'Bukti ${item.customer.nama}',
                                              ),
                                              icon: const Icon(
                                                Icons.image_outlined,
                                                size: 16,
                                              ),
                                              label: const Text('Lihat bukti'),
                                            ),
                                          if (pay.status ==
                                              PaymentStatus.pending) ...[
                                            FilledButton(
                                              onPressed: () => _approve(item),
                                              child: const Text('Setujui'),
                                            ),
                                            OutlinedButton(
                                              style: OutlinedButton.styleFrom(
                                                foregroundColor:
                                                    AppColors.error,
                                              ),
                                              onPressed: () => _reject(item),
                                              child: const Text('Tolak'),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, int? status) {
    return ChoiceChip(
      label: Text(label),
      selected: _statusFilter == status,
      onSelected: (_) {
        setState(() => _statusFilter = status);
        _loadData();
      },
    );
  }
}
