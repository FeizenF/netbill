import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/billing_repository.dart';
import 'package:netbill/data/repositories/customer_repository.dart';
import 'package:netbill/data/repositories/settings_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/shared/widgets/dialog_controller_scope.dart';
import 'package:netbill/shared/widgets/state_views.dart';
import 'package:netbill/shared/widgets/status_badge.dart';

class AdminBillingScreen extends StatefulWidget {
  const AdminBillingScreen({super.key});

  @override
  State<AdminBillingScreen> createState() => _AdminBillingScreenState();
}

class _AdminBillingScreenState extends State<AdminBillingScreen> {
  bool _loading = true;
  String? _error;
  int? _statusFilter;
  List<InvoiceWithDetails> _invoices = [];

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
      final list = await context.read<BillingRepository>().getAllInvoices(
            requestingRole: auth.user!.role,
            statusFilter: _statusFilter,
          );
      if (!mounted) return;
      setState(() {
        _invoices = list;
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

  Future<void> _generateMonthlyInvoices() async {
    final settings = await context.read<SettingsRepository>().getSettings();
    if (!mounted) return;

    final now = DateTime.now();
    var selectedYear = now.year;
    var selectedMonth = now.month;
    var dueDay = settings.tanggalJatuhTempo.clamp(1, 28);

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final period =
              '$selectedYear-${selectedMonth.toString().padLeft(2, '0')}';
          return AlertDialog(
            title: const Text('Buat Tagihan Bulanan'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tagihan akan dibuat untuk semua pelanggan berstatus Aktif. Pelanggan yang sudah punya tagihan di periode ini akan dilewati otomatis.',
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: selectedMonth,
                        decoration: const InputDecoration(labelText: 'Bulan'),
                        items: List.generate(
                          12,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text(
                              AppFormatters.periodLabel(
                                '2026-${(i + 1).toString().padLeft(2, '0')}',
                              ).split(' ').first,
                            ),
                          ),
                        ),
                        onChanged: (v) {
                          if (v != null) {
                            setDialogState(() => selectedMonth = v);
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    SizedBox(
                      width: 100,
                      child: DropdownButtonFormField<int>(
                        initialValue: selectedYear,
                        decoration: const InputDecoration(labelText: 'Tahun'),
                        items: [now.year - 1, now.year, now.year + 1]
                            .map(
                              (y) => DropdownMenuItem(
                                value: y,
                                child: Text('$y'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setDialogState(() => selectedYear = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: dueDay,
                  decoration: const InputDecoration(
                    labelText: 'Tanggal Jatuh Tempo',
                  ),
                  items: List.generate(
                    28,
                    (i) => DropdownMenuItem(
                      value: i + 1,
                      child: Text('Tanggal ${i + 1}'),
                    ),
                  ),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => dueDay = v);
                  },
                ),
                const SizedBox(height: 8),
                Text(
                  'Periode: ${AppFormatters.periodLabel(period)}',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Buat tagihan'),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed != true || !mounted) return;

    final auth = context.read<AuthProvider>();
    final period = '$selectedYear-${selectedMonth.toString().padLeft(2, '0')}';
    final dueDate = DateTime(selectedYear, selectedMonth, dueDay);

    try {
      final result =
          await context.read<BillingRepository>().generateMonthlyInvoices(
                adminUserId: auth.user!.id,
                requestingRole: auth.user!.role,
                periode: period,
                dueDate: dueDate,
              );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Selesai: ${result.createdCount} tagihan dibuat, ${result.skippedCount} dilewati (sudah ada/non-aktif).',
          ),
        ),
      );
      _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal membuat tagihan: $e')),
      );
    }
  }

  Future<void> _createSingleInvoice() async {
    final auth = context.read<AuthProvider>();
    final customerRepo = context.read<CustomerRepository>();
    final settingsRepo = context.read<SettingsRepository>();
    final billingRepo = context.read<BillingRepository>();
    final customers = await customerRepo.getAllCustomers(
      requestingRole: auth.user!.role,
    );
    final settings = await settingsRepo.getSettings();
    if (!mounted) return;

    if (customers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Belum ada pelanggan terdaftar.')),
      );
      return;
    }

    final formKey = GlobalKey<FormState>();
    int selectedCustId = customers.first.id;
    final now = DateTime.now();
    final periodCtrl = TextEditingController(
      text: AppFormatters.toPeriodKey(now),
    );
    final amountCtrl = TextEditingController(text: '150000');

    final created = await showDialog<bool>(
      context: context,
      builder: (_) => DialogControllerScope(
        controllers: [periodCtrl, amountCtrl],
        builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Buat Tagihan Satuan'),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<int>(
                  initialValue: selectedCustId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Pelanggan'),
                  items: customers
                      .map(
                        (c) => DropdownMenuItem(
                          value: c.id,
                          child: Text(
                            '${c.nama} (${c.nomorPelanggan})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedCustId = v);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: periodCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Periode (YYYY-MM)',
                    hintText: 'Contoh: 2026-12',
                  ),
                  validator: (v) {
                    if (v == null || !RegExp(r'^\d{4}-\d{2}$').hasMatch(v.trim())) {
                      return 'Gunakan format YYYY-MM';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: amountCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Nominal (Rupiah)',
                  ),
                  validator: (v) => AppValidators.positiveInt(v, 'Nominal'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                final parts = periodCtrl.text.trim().split('-');
                final year = int.parse(parts[0]);
                final month = int.parse(parts[1]);
                final dueDay = settings.tanggalJatuhTempo.clamp(1, 28);
                final amount = int.parse(
                  amountCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
                );
                try {
                  await billingRepo.createSingleInvoice(
                        adminUserId: auth.user!.id,
                        requestingRole: auth.user!.role,
                        customerId: selectedCustId,
                        periode: periodCtrl.text.trim(),
                        amount: amount,
                        dueDate: DateTime(year, month, dueDay),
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
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
      ),
    );

    if (created == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tagihan satuan berhasil dibuat.')),
      );
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Kelola Tagihan'),
        actions: [
          IconButton(
            tooltip: 'Buat tagihan satuan',
            onPressed: _createSingleInvoice,
            icon: const Icon(Icons.note_add_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _generateMonthlyInvoices,
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Buat tagihan bulanan (semua pelanggan aktif)'),
              ),
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
            child: Row(
              children: [
                _filterChip('Semua', null),
                const SizedBox(width: 8),
                _filterChip('Belum dibayar', InvoiceStatus.unpaid),
                const SizedBox(width: 8),
                _filterChip('Menunggu', InvoiceStatus.pendingVerification),
                const SizedBox(width: 8),
                _filterChip('Lunas', InvoiceStatus.paid),
                const SizedBox(width: 8),
                _filterChip('Ditolak', InvoiceStatus.rejected),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: _loading
                ? const LoadingView()
                : _error != null
                    ? ErrorStateView(message: _error!, onRetry: _loadData)
                    : _invoices.isEmpty
                        ? const EmptyStateView(
                            icon: Icons.receipt_long_outlined,
                            title: 'Belum ada tagihan',
                          )
                        : RefreshIndicator(
                            onRefresh: _loadData,
                            child: ListView.separated(
                              itemCount: _invoices.length,
                              separatorBuilder: (_, _) => const Divider(),
                              itemBuilder: (context, index) {
                                final item = _invoices[index];
                                final inv = item.invoice;
                                return ListTile(
                                  title: Text(
                                    '${item.customer.nama} — ${AppFormatters.periodLabel(inv.periode)}',
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${AppFormatters.rupiah(inv.amount)} • Jatuh tempo ${AppFormatters.date(inv.dueDate)}',
                                      ),
                                      const SizedBox(height: 4),
                                      StatusBadge.invoice(
                                        inv.status,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  isThreeLine: true,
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
