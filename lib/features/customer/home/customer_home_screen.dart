import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/services/local_notification_service.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/billing_repository.dart';
import 'package:netbill/data/repositories/notification_repository.dart';
import 'package:netbill/data/repositories/package_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/features/customer/bills/bill_detail_screen.dart';
import 'package:netbill/features/customer/bills/payment_submit_screen.dart';
import 'package:netbill/features/customer/notifications/notifications_screen.dart';
import 'package:netbill/features/customer/packages/packages_screen.dart';
import 'package:netbill/shared/widgets/info_row.dart';
import 'package:netbill/shared/widgets/state_views.dart';
import 'package:netbill/shared/widgets/status_badge.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key, this.onSwitchToBills});

  final VoidCallback? onSwitchToBills;

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  bool _loading = true;
  String? _error;

  Customer? _customer;
  InternetPackage? _activePackage;
  InvoiceWithDetails? _currentInvoice;
  PaymentWithDetails? _lastApprovedPayment;
  int _unreadNotifications = 0;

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
      final billingRepo = context.read<BillingRepository>();
      final packageRepo = context.read<PackageRepository>();
      final notifRepo = context.read<NotificationRepository>();

      await auth.refreshProfile();
      final user = auth.user;
      final customer = auth.customer;
      if (user == null || customer == null) {
        throw const FormatException('Data pelanggan tidak ditemukan.');
      }

      final results = await Future.wait([
        packageRepo.getPackageById(customer.paketId),
        billingRepo.getCustomerInvoices(
          requestingUserId: user.id,
          requestingRole: user.role,
          customerId: customer.id,
        ),
        billingRepo.getCustomerPaymentHistory(
          requestingUserId: user.id,
          requestingRole: user.role,
          customerId: customer.id,
        ),
        notifRepo.getUnreadCount(user.id),
      ]);

      final activePkg = results[0] as InternetPackage?;
      final invoices = results[1] as List<InvoiceWithDetails>;
      final payments = results[2] as List<PaymentWithDetails>;
      final unread = results[3] as int;

      // Prioritaskan tagihan yang perlu tindakan (belum dibayar / ditolak / menunggu), jika tidak ada tampilkan tagihan terbaru.
      InvoiceWithDetails? primaryInvoice;
      for (final item in invoices) {
        if (item.invoice.status == InvoiceStatus.rejected ||
            item.invoice.status == InvoiceStatus.unpaid ||
            item.invoice.status == InvoiceStatus.pendingVerification) {
          primaryInvoice = item;
          break;
        }
      }
      primaryInvoice ??= invoices.isNotEmpty ? invoices.first : null;

      // Jadwalkan pengingat lokal jatuh tempo jika masih ada tagihan belum dibayar.
      for (final item in invoices) {
        if (item.invoice.status == InvoiceStatus.unpaid ||
            item.invoice.status == InvoiceStatus.rejected) {
          await LocalNotificationService.instance.scheduleDueDateReminder(
            invoiceId: item.invoice.id,
            periodLabel: AppFormatters.periodLabel(item.invoice.periode),
            amountText: AppFormatters.rupiah(item.invoice.amount),
            dueDate: item.invoice.dueDate,
          );
        } else if (item.invoice.status == InvoiceStatus.paid) {
          await LocalNotificationService.instance
              .cancelInvoiceReminders(item.invoice.id);
        }
      }

      PaymentWithDetails? lastPaid;
      for (final p in payments) {
        if (p.payment.status == PaymentStatus.approved) {
          lastPaid = p;
          break;
        }
      }

      if (!mounted) return;
      setState(() {
        _customer = customer;
        _activePackage = activePkg;
        _currentInvoice = primaryInvoice;
        _lastApprovedPayment = lastPaid;
        _unreadNotifications = unread;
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

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
    );
    _loadData();
  }

  Future<void> _openPackages() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const PackagesScreen()),
    );
    _loadData();
  }

  Future<void> _openBillDetail(int invoiceId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BillDetailScreen(invoiceId: invoiceId),
      ),
    );
    _loadData();
  }

  Future<void> _openPayBill(InvoiceWithDetails details) async {
    final submitted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => PaymentSubmitScreen(invoiceDetails: details),
      ),
    );
    if (submitted == true) {
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authCustomer = context.watch<AuthProvider>().customer;
    final customer = _customer ?? authCustomer;

    return Column(
      children: [
        AppBar(
          primary: true,
          titleSpacing: AppSpacing.screen,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                customer?.nama ?? 'NetBill',
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              if (customer != null)
                Text(
                  'ID ${customer.nomorPelanggan}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: 'Notifikasi',
              onPressed: _openNotifications,
              icon: Badge(
                isLabelVisible: _unreadNotifications > 0,
                label: Text(
                  _unreadNotifications > 99 ? '99+' : '$_unreadNotifications',
                ),
                backgroundColor: AppColors.error,
                child: const Icon(Icons.notifications_none_rounded),
              ),
            ),
            const SizedBox(width: 4),
          ],
        ),
        Expanded(
          child: _loading
              ? const LoadingView()
              : _error != null
                  ? ErrorStateView(message: _error!, onRetry: _loadData)
                  : RefreshIndicator(
                      onRefresh: _loadData,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.all(AppSpacing.screen),
                        children: [
                          if (customer != null) ...[
                            _buildServiceStatusStrip(
                              context,
                              customer.statusLayanan,
                            ),
                            const SizedBox(height: AppSpacing.screen),
                          ],

                          // FOKUS UTAMA: Blok Tagihan Bulan Ini
                          _buildBillingBlock(context),
                          const SizedBox(height: AppSpacing.screen),

                          // Paket internet aktif
                          _buildPackageSection(context),
                          const SizedBox(height: AppSpacing.screen),

                          // Pembayaran terakhir
                          _buildLastPaymentSection(context),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                      ),
                    ),
        ),
      ],
    );
  }

  Widget _buildServiceStatusStrip(BuildContext context, int status) {
    final Color bgColor;
    final Color borderColor;
    switch (status) {
      case ServiceStatus.active:
        bgColor = AppColors.surface;
        borderColor = AppColors.border;
        break;
      case ServiceStatus.isolated:
        bgColor = AppColors.errorBg;
        borderColor = AppColors.error.withValues(alpha: 0.28);
        break;
      default:
        bgColor = AppColors.surface;
        borderColor = AppColors.border;
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Status layanan',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(child: StatusBadge.service(status, compact: true)),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            ServiceStatus.description(status),
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: status == ServiceStatus.isolated
                      ? AppColors.error
                      : AppColors.textSecondary,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildBillingBlock(BuildContext context) {
    final invDetails = _currentInvoice;
    if (invDetails == null) {
      return SurfaceSection(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tagihan bulan ini',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Belum ada tagihan yang diterbitkan untuk akun Anda.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: AppColors.textSecondary,
                  ),
            ),
          ],
        ),
      );
    }

    final invoice = invDetails.invoice;
    final status = invoice.status;
    final canPay = status == InvoiceStatus.unpaid || status == InvoiceStatus.rejected;
    final isOverdue = canPay &&
        DateTime.now().isAfter(
          DateTime(
            invoice.dueDate.year,
            invoice.dueDate.month,
            invoice.dueDate.day,
            23,
            59,
          ),
        );

    return Container(
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: canPay
              ? AppColors.primary.withValues(alpha: 0.35)
              : AppColors.border,
          width: canPay ? 1.2 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tagihan bulan ini',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppFormatters.periodLabel(invoice.periode),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Flexible(child: StatusBadge.invoice(status)),
            ],
          ),
          const SizedBox(height: AppSpacing.screen),

          // Nominal tagihan adalah teks terbesar di Beranda
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              AppFormatters.rupiah(invoice.amount),
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontSize: 34,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
            ),
          ),
          const SizedBox(height: AppSpacing.sm),

          // Jatuh tempo & sisa hari
          Row(
            children: [
              Icon(
                Icons.event_outlined,
                size: 16,
                color: isOverdue ? AppColors.error : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  status == InvoiceStatus.paid
                      ? 'Jatuh tempo ${AppFormatters.date(invoice.dueDate)} • Sudah lunas'
                      : 'Jatuh tempo ${AppFormatters.date(invoice.dueDate)} • ${AppFormatters.dueCountdown(invoice.dueDate)}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: isOverdue
                            ? AppColors.error
                            : AppColors.textSecondary,
                        fontWeight:
                            isOverdue ? FontWeight.w600 : FontWeight.w400,
                      ),
                ),
              ),
            ],
          ),

          // Tampilkan alasan penolakan jika bukti ditolak
          if (status == InvoiceStatus.rejected &&
              invDetails.latestPayment?.verificationReason != null) ...[
            const SizedBox(height: AppSpacing.md),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(AppSpacing.md),
              decoration: BoxDecoration(
                color: AppColors.errorBg,
                borderRadius: BorderRadius.circular(AppRadius.button),
              ),
              child: Text(
                'Bukti ditolak: ${invDetails.latestPayment!.verificationReason!}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppColors.error,
                      fontWeight: FontWeight.w500,
                    ),
              ),
            ),
          ],

          const SizedBox(height: AppSpacing.lg),

          if (canPay)
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => _openPayBill(invDetails),
                child: Text(
                  status == InvoiceStatus.rejected
                      ? 'Unggah ulang bukti'
                      : 'Bayar tagihan',
                ),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => _openBillDetail(invoice.id),
                child: Text(
                  status == InvoiceStatus.paid
                      ? 'Lihat bukti bayar'
                      : 'Lihat detail tagihan',
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildPackageSection(BuildContext context) {
    final pkg = _activePackage;
    return SurfaceSection(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.screen,
        AppSpacing.screen,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Paket internet Anda',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              TextButton(
                onPressed: _openPackages,
                child: const Text('Lihat paket'),
              ),
            ],
          ),
          const Divider(),
          if (pkg == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text(
                'Belum ada paket aktif terdaftar.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            )
          else ...[
            InfoRow(label: 'Nama paket', value: pkg.nama),
            const Divider(),
            InfoRow(label: 'Kecepatan', value: pkg.kecepatan),
            const Divider(),
            InfoRow(
              label: 'Biaya bulanan',
              value: '${AppFormatters.rupiah(pkg.harga)} / bulan',
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLastPaymentSection(BuildContext context) {
    final last = _lastApprovedPayment;
    return SurfaceSection(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.screen,
        AppSpacing.screen,
        AppSpacing.sm,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Pembayaran terakhir',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (widget.onSwitchToBills != null)
                TextButton(
                  onPressed: widget.onSwitchToBills,
                  child: const Text('Semua tagihan'),
                ),
            ],
          ),
          const Divider(),
          if (last == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
              child: Text(
                'Belum ada pembayaran yang diverifikasi.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
              ),
            )
          else
            InkWell(
              onTap: () => _openBillDetail(last.invoice.id),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppFormatters.periodLabel(last.invoice.periode),
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Diverifikasi ${AppFormatters.date(last.payment.verifiedAt ?? last.payment.createdAt)}',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          AppFormatters.rupiah(last.payment.amount),
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                color: AppColors.success,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Lihat bukti',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
