import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/package_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/shared/widgets/confirm_dialog.dart';
import 'package:netbill/shared/widgets/dialog_controller_scope.dart';
import 'package:netbill/shared/widgets/state_views.dart';
import 'package:netbill/shared/widgets/status_badge.dart';

class AdminServiceRequestsScreen extends StatefulWidget {
  const AdminServiceRequestsScreen({super.key});

  @override
  State<AdminServiceRequestsScreen> createState() =>
      _AdminServiceRequestsScreenState();
}

class _AdminServiceRequestsScreenState
    extends State<AdminServiceRequestsScreen> {
  bool _loading = true;
  String? _error;

  List<PackageChangeWithDetails> _changeRequests = [];
  List<InstallationRequestWithDetails> _installRequests = [];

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
      final repo = context.read<PackageRepository>();
      final results = await Future.wait([
        repo.getAllPackageChangeRequests(requestingRole: auth.user!.role),
        repo.getAllInstallationRequests(requestingRole: auth.user!.role),
      ]);
      if (!mounted) return;
      setState(() {
        _changeRequests = results[0] as List<PackageChangeWithDetails>;
        _installRequests = results[1] as List<InstallationRequestWithDetails>;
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

  Future<void> _approvePackageChange(PackageChangeWithDetails item) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Setujui perubahan paket?',
      message:
          'Paket ${item.customer.nama} akan diubah menjadi ${item.toPackage?.nama ?? "paket tujuan"}.',
      confirmLabel: 'Setujui',
    );
    if (!confirmed || !mounted) return;

    try {
      final auth = context.read<AuthProvider>();
      await context.read<PackageRepository>().processPackageChangeRequest(
            adminUserId: auth.user!.id,
            requestingRole: auth.user!.role,
            requestId: item.request.id,
            approve: true,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Perubahan paket disetujui.')),
      );
      _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _rejectPackageChange(PackageChangeWithDetails item) async {
    final formKey = GlobalKey<FormState>();
    final reasonCtrl = TextEditingController();
    final done = await showDialog<bool>(
      context: context,
      builder: (_) => DialogControllerScope(
        controllers: [reasonCtrl],
        builder: (ctx) => AlertDialog(
        title: const Text('Tolak perubahan paket'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: reasonCtrl,
            maxLines: 2,
            decoration: const InputDecoration(labelText: 'Alasan penolakan'),
            validator: (v) => AppValidators.requiredText(v, 'Alasan penolakan'),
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
              final auth = context.read<AuthProvider>();
              await context
                  .read<PackageRepository>()
                  .processPackageChangeRequest(
                    adminUserId: auth.user!.id,
                    requestingRole: auth.user!.role,
                    requestId: item.request.id,
                    approve: false,
                    reason: reasonCtrl.text,
                  );
              if (ctx.mounted) Navigator.of(ctx).pop(true);
            },
            child: const Text('Tolak'),
          ),
        ],
      ),
      ),
    );
    if (done == true && mounted) {
      _loadData();
    }
  }

  Future<void> _editInstallation(InstallationRequestWithDetails item) async {
    final req = item.request;
    int selectedStatus = req.status;
    final techCtrl = TextEditingController(text: req.assignedTechnisi ?? '');
    final scheduleCtrl = TextEditingController(text: req.jadwalKunjungan ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => DialogControllerScope(
        controllers: [techCtrl, scheduleCtrl],
        builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Kelola Pemasangan Baru'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${req.namaPemohon} (${req.noHp})'),
                Text(
                  req.alamatPemasangan,
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: selectedStatus,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: const [
                    DropdownMenuItem(
                      value: RequestStatus.pending,
                      child: Text('Menunggu konfirmasi'),
                    ),
                    DropdownMenuItem(
                      value: RequestStatus.approved,
                      child: Text('Disetujui / Dijadwalkan'),
                    ),
                    DropdownMenuItem(
                      value: RequestStatus.completed,
                      child: Text('Selesai'),
                    ),
                    DropdownMenuItem(
                      value: RequestStatus.rejected,
                      child: Text('Ditolak'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedStatus = v);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: techCtrl,
                  decoration: const InputDecoration(labelText: 'Nama Teknisi'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: scheduleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Jadwal Kunjungan',
                    hintText: 'Contoh: Senin, 09.00 - 11.00 WIB',
                  ),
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
                final auth = context.read<AuthProvider>();
                await context
                    .read<PackageRepository>()
                    .updateInstallationRequest(
                      adminUserId: auth.user!.id,
                      requestingRole: auth.user!.role,
                      requestId: req.id,
                      status: selectedStatus,
                      assignedTechnisi: techCtrl.text,
                      jadwalKunjungan: scheduleCtrl.text,
                    );
                if (ctx.mounted) Navigator.of(ctx).pop(true);
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
      ),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengajuan pemasangan diperbarui.')),
      );
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Permintaan Layanan'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Ubah Paket'),
              Tab(text: 'Pemasangan Baru'),
            ],
          ),
        ),
        body: _loading
            ? const LoadingView()
            : _error != null
                ? ErrorStateView(message: _error!, onRetry: _loadData)
                : TabBarView(
                    children: [
                      _buildPackageChangeTab(),
                      _buildInstallationTab(),
                    ],
                  ),
      ),
    );
  }

  Widget _buildPackageChangeTab() {
    if (_changeRequests.isEmpty) {
      return const EmptyStateView(
        icon: Icons.swap_horiz_outlined,
        title: 'Belum ada pengajuan ubah paket',
      );
    }
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        itemCount: _changeRequests.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (context, index) {
          final item = _changeRequests[index];
          final req = item.request;
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item.customer.nama} (${item.customer.nomorPelanggan})',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    StatusBadge.request(req.status, compact: true),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '${item.fromPackage?.nama ?? "-"} → ${item.toPackage?.nama ?? "-"}',
                ),
                Text(
                  'Diajukan ${AppFormatters.dateTime(req.createdAt)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                if (req.status == RequestStatus.pending) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      FilledButton(
                        onPressed: () => _approvePackageChange(item),
                        child: const Text('Setujui'),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                        ),
                        onPressed: () => _rejectPackageChange(item),
                        child: const Text('Tolak'),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildInstallationTab() {
    if (_installRequests.isEmpty) {
      return const EmptyStateView(
        icon: Icons.home_work_outlined,
        title: 'Belum ada pengajuan pemasangan baru',
      );
    }
    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView.separated(
        itemCount: _installRequests.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (context, index) {
          final item = _installRequests[index];
          final req = item.request;
          return ListTile(
            title: Text(
              '${req.namaPemohon} — ${item.package?.nama ?? "Paket"}',
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${req.noHp} • ${req.alamatPemasangan}'),
                Text(
                  'Biaya pasang ${AppFormatters.rupiah(req.biayaPasang)}'
                  '${req.assignedTechnisi != null ? " • Teknisi: ${req.assignedTechnisi}" : ""}',
                ),
                const SizedBox(height: 4),
                StatusBadge.request(req.status, compact: true),
              ],
            ),
            isThreeLine: true,
            trailing: const Icon(Icons.edit_outlined),
            onTap: () => _editInstallation(item),
          );
        },
      ),
    );
  }
}
