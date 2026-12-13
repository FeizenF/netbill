import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/billing_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/features/customer/bills/bill_detail_screen.dart';
import 'package:netbill/shared/widgets/state_views.dart';
import 'package:netbill/shared/widgets/status_badge.dart';

class BillsScreen extends StatefulWidget {
  const BillsScreen({super.key});

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  bool _loading = true;
  String? _error;
  int _activeTab = 0; // 0 = Daftar Tagihan, 1 = Riwayat Pembayaran
  int? _statusFilter;

  List<InvoiceWithDetails> _invoices = [];
  List<PaymentWithDetails> _payments = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (!_loading && mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final auth = context.read<AuthProvider>();
      final user = auth.user;
      final customer = auth.customer;
      if (user == null || customer == null) {
        throw const FormatException('Sesi pelanggan tidak tersedia.');
      }

      final repo = context.read<BillingRepository>();
      final results = await Future.wait([
        repo.getCustomerInvoices(
          requestingUserId: user.id,
          requestingRole: user.role,
          customerId: customer.id,
        ),
        repo.getCustomerPaymentHistory(
          requestingUserId: user.id,
          requestingRole: user.role,
          customerId: customer.id,
        ),
      ]);

      if (!mounted) return;
      setState(() {
        _invoices = results[0] as List<InvoiceWithDetails>;
        _payments = results[1] as List<PaymentWithDetails>;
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

  List<InvoiceWithDetails> get _filteredInvoices {
    if (_statusFilter == null) return _invoices;
    return _invoices.where((e) => e.invoice.status == _statusFilter).toList();
  }

  Future<void> _openDetail(int invoiceId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BillDetailScreen(invoiceId: invoiceId),
      ),
    );
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppBar(primary: true, title: const Text('Tagihan & Pembayaran')),
        Container(
          color: AppColors.surface,
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            AppSpacing.md,
            AppSpacing.screen,
            AppSpacing.md,
          ),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Daftar Tagihan')),
                ButtonSegment(value: 1, label: Text('Riwayat Bayar')),
              ],
              selected: {_activeTab},
              showSelectedIcon: false,
              onSelectionChanged: (values) =>
                  setState(() => _activeTab = values.first),
            ),
          ),
        ),
        if (_activeTab == 0)
          Container(
            width: double.infinity,
            color: AppColors.surface,
            padding: const EdgeInsets.only(bottom: AppSpacing.md),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screen,
              ),
              child: Row(
                children: [
                  _buildFilterChip('Semua', null),
                  const SizedBox(width: AppSpacing.sm),
                  _buildFilterChip('Belum dibayar', InvoiceStatus.unpaid),
                  const SizedBox(width: AppSpacing.sm),
                  _buildFilterChip(
                    'Menunggu verifikasi',
                    InvoiceStatus.pendingVerification,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  _buildFilterChip('Lunas', InvoiceStatus.paid),
                  const SizedBox(width: AppSpacing.sm),
                  _buildFilterChip('Ditolak', InvoiceStatus.rejected),
                ],
              ),
            ),
          ),
        const Divider(),
        Expanded(
          child: _loading
              ? const LoadingView()
              : _error != null
                  ? ErrorStateView(message: _error!, onRetry: _loadData)
                  : _activeTab == 0
                      ? _buildInvoiceList()
                      : _buildPaymentHistoryList(),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, int? value) {
    final selected = _statusFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppColors.primaryTint,
      labelStyle: TextStyle(
        fontFamily: AppTheme.fontFamily,
        fontSize: 13,
        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
        color: selected ? AppColors.primary : AppColors.textSecondary,
      ),
      side: BorderSide(
        color: selected ? AppColors.primary : AppColors.border,
      ),
      onSelected: (_) => setState(() => _statusFilter = value),
    );
  }

  Widget _buildInvoiceList() {
    final items = _filteredInvoices;
    if (items.isEmpty) {
      return EmptyStateView(
        icon: Icons.receipt_long_outlined,
        title: 'Belum ada tagihan',
        subtitle: _statusFilter == null
            ? 'Tagihan bulanan Anda akan muncul di sini setelah diterbitkan.'
            : 'Tidak ada tagihan dengan status tersebut.',
        actionLabel: _statusFilter != null ? 'Tampilkan semua' : null,
        onAction: _statusFilter != null
            ? () => setState(() => _statusFilter = null)
            : null,
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        itemCount: items.length,
        separatorBuilder: (_, _) => const Divider(indent: AppSpacing.screen),
        itemBuilder: (context, index) {
          final item = items[index];
          final inv = item.invoice;
          return Material(
            color: AppColors.surface,
            child: InkWell(
              onTap: () => _openDetail(inv.id),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.screen),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            AppFormatters.periodLabel(inv.periode),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        StatusBadge.invoice(inv.status, compact: true),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppFormatters.rupiah(inv.amount),
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.textMuted,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      inv.status == InvoiceStatus.paid
                          ? 'Jatuh tempo ${AppFormatters.date(inv.dueDate)}'
                          : 'Jatuh tempo ${AppFormatters.date(inv.dueDate)} • ${AppFormatters.dueCountdown(inv.dueDate)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (inv.status == InvoiceStatus.rejected &&
                        item.latestPayment?.verificationReason != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Alasan ditolak: ${item.latestPayment!.verificationReason!}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.error,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPaymentHistoryList() {
    if (_payments.isEmpty) {
      return const EmptyStateView(
        icon: Icons.history_rounded,
        title: 'Belum ada riwayat pembayaran',
        subtitle:
            'Bukti pembayaran yang Anda kirim akan tercatat di halaman ini.',
      );
    }

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        itemCount: _payments.length,
        separatorBuilder: (_, _) => const Divider(indent: AppSpacing.screen),
        itemBuilder: (context, index) {
          final item = _payments[index];
          final pay = item.payment;
          return Material(
            color: AppColors.surface,
            child: InkWell(
              onTap: () => _openDetail(item.invoice.id),
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.screen),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Tagihan ${AppFormatters.periodLabel(item.invoice.periode)}',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        StatusBadge.payment(pay.status, compact: true),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppFormatters.rupiah(pay.amount),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Dikirim ${AppFormatters.dateTime(pay.createdAt)}'
                      '${pay.paymentMethodName != null ? " • ${pay.paymentMethodName}" : ""}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (pay.status == PaymentStatus.rejected &&
                        pay.verificationReason != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Alasan: ${pay.verificationReason!}',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: AppColors.error,
                            ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
