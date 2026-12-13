import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/package_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/features/auth/new_installation_screen.dart';
import 'package:netbill/shared/widgets/confirm_dialog.dart';
import 'package:netbill/shared/widgets/info_row.dart';
import 'package:netbill/shared/widgets/state_views.dart';
import 'package:netbill/shared/widgets/status_badge.dart';

class PackagesScreen extends StatefulWidget {
  const PackagesScreen({super.key});

  @override
  State<PackagesScreen> createState() => _PackagesScreenState();
}

class _PackagesScreenState extends State<PackagesScreen> {
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  List<InternetPackage> _packages = [];
  List<PackageChangeWithDetails> _changeRequests = [];
  List<InstallationRequestWithDetails> _installRequests = [];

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
      final repo = context.read<PackageRepository>();
      await auth.refreshProfile();
      final user = auth.user;
      final customer = auth.customer;
      if (user == null || customer == null) {
        throw const FormatException('Data pelanggan tidak ditemukan.');
      }

      final results = await Future.wait([
        repo.getPackages(onlyActive: true),
        repo.getCustomerPackageChangeRequests(
          requestingUserId: user.id,
          customerId: customer.id,
        ),
        repo.getCustomerInstallationRequests(
          requestingUserId: user.id,
          customerId: customer.id,
        ),
      ]);

      if (!mounted) return;
      setState(() {
        _packages = results[0] as List<InternetPackage>;
        _changeRequests = results[1] as List<PackageChangeWithDetails>;
        _installRequests = results[2] as List<InstallationRequestWithDetails>;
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

  bool get _hasPendingChange =>
      _changeRequests.any((r) => r.request.status == RequestStatus.pending);

  Future<void> _requestChange(InternetPackage targetPkg) async {
    if (_submitting) return;
    final auth = context.read<AuthProvider>();
    final customer = auth.customer;
    final user = auth.user;
    if (customer == null || user == null) return;

    InternetPackage? currentPkg;
    for (final p in _packages) {
      if (p.id == customer.paketId) {
        currentPkg = p;
        break;
      }
    }

    final isUpgrade = currentPkg == null || targetPkg.harga >= currentPkg.harga;
    final actionLabel = isUpgrade ? 'upgrade' : 'downgrade';

    final confirmed = await showConfirmDialog(
      context,
      title: 'Ajukan $actionLabel paket?',
      message:
          'Anda akan mengajukan perubahan ke paket ${targetPkg.nama} (${targetPkg.kecepatan}) dengan tarif ${AppFormatters.rupiah(targetPkg.harga)}/bulan. Perubahan memerlukan persetujuan admin.',
      confirmLabel: 'Ajukan perubahan',
    );
    if (!confirmed || !mounted) return;

    setState(() => _submitting = true);
    try {
      final repo = context.read<PackageRepository>();
      await repo.submitPackageChangeRequest(
        requestingUserId: user.id,
        customerId: customer.id,
        toPackageId: targetPkg.id,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pengajuan perubahan paket dikirim. Menunggu persetujuan admin.',
          ),
        ),
      );
      await _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _openNewInstallation() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const NewInstallationScreen()),
    );
    if (created == true) {
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    final customer = context.watch<AuthProvider>().customer;
    final currentPkgId = customer?.paketId;

    InternetPackage? currentPkg;
    for (final p in _packages) {
      if (p.id == currentPkgId) {
        currentPkg = p;
        break;
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Paket & Layanan')),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _loadData)
              : RefreshIndicator(
                  onRefresh: _loadData,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(AppSpacing.screen),
                    children: [
                      Text(
                        'Pilihan paket internet',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Perubahan paket (upgrade/downgrade) akan aktif setelah disetujui admin.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: AppSpacing.md),

                      if (_packages.isEmpty)
                        const EmptyStateView(
                          icon: Icons.wifi_tethering_off_rounded,
                          title: 'Belum ada paket tersedia',
                        )
                      else
                        SurfaceSection(
                          padding: EdgeInsets.zero,
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _packages.length,
                            separatorBuilder: (_, _) => const Divider(),
                            itemBuilder: (context, index) {
                              final pkg = _packages[index];
                              final isCurrent = pkg.id == currentPkgId;
                              final isUpgrade = currentPkg == null ||
                                  pkg.harga >= currentPkg.harga;

                              return Padding(
                                padding: const EdgeInsets.all(AppSpacing.screen),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                pkg.nama,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .titleMedium,
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                'Kecepatan hingga ${pkg.kecepatan}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall,
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (isCurrent)
                                          const StatusBadge(
                                            label: 'Paket aktif',
                                            icon: Icons.check_circle_outline,
                                            foregroundColor: AppColors.success,
                                            backgroundColor: AppColors.successBg,
                                            compact: true,
                                          ),
                                      ],
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Text(
                                      '${AppFormatters.rupiah(pkg.harga)} / bulan',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Biaya pemasangan baru: ${AppFormatters.rupiah(pkg.biayaPasang)}',
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                    if (!isCurrent) ...[
                                      const SizedBox(height: AppSpacing.md),
                                      SizedBox(
                                        width: double.infinity,
                                        child: OutlinedButton(
                                          onPressed: (_submitting ||
                                                  _hasPendingChange)
                                              ? null
                                              : () => _requestChange(pkg),
                                          child: Text(
                                            _hasPendingChange
                                                ? 'Pengajuan sebelumnya sedang diproses'
                                                : (isUpgrade
                                                    ? 'Ajukan upgrade paket'
                                                    : 'Ajukan downgrade paket'),
                                          ),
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

                      // Pemasangan baru
                      SurfaceSection(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Pemasangan layanan baru',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Ingin memasang sambungan baru di alamat lain atau untuk keluarga? Ajukan jadwal pemasangan di sini.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton(
                                onPressed: _openNewInstallation,
                                child: const Text('Ajukan pemasangan baru'),
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Riwayat pengajuan perubahan paket
                      if (_changeRequests.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Riwayat pengajuan ubah paket',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SurfaceSection(
                          padding: EdgeInsets.zero,
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _changeRequests.length,
                            separatorBuilder: (_, _) => const Divider(),
                            itemBuilder: (context, index) {
                              final item = _changeRequests[index];
                              return Padding(
                                padding: const EdgeInsets.all(AppSpacing.screen),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            '${item.fromPackage?.nama ?? "-"} → ${item.toPackage?.nama ?? "-"}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall,
                                          ),
                                        ),
                                        StatusBadge.request(
                                          item.request.status,
                                          compact: true,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Diajukan ${AppFormatters.dateTime(item.request.createdAt)}',
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                    if (item.request.adminReason != null &&
                                        item.request.adminReason!
                                            .isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Catatan admin: ${item.request.adminReason!}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(color: AppColors.error),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],

                      // Riwayat pengajuan pemasangan baru milik pelanggan
                      if (_installRequests.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.lg),
                        Text(
                          'Riwayat pengajuan pemasangan',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        SurfaceSection(
                          padding: EdgeInsets.zero,
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _installRequests.length,
                            separatorBuilder: (_, _) => const Divider(),
                            itemBuilder: (context, index) {
                              final item = _installRequests[index];
                              final req = item.request;
                              return Padding(
                                padding: const EdgeInsets.all(AppSpacing.screen),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item.package?.nama ??
                                                'Pemasangan baru',
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall,
                                          ),
                                        ),
                                        StatusBadge.request(
                                          req.status,
                                          compact: true,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      req.alamatPemasangan,
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                    if (req.assignedTechnisi != null ||
                                        req.jadwalKunjungan != null) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        'Teknisi: ${req.assignedTechnisi ?? "-"} • Jadwal: ${req.jadwalKunjungan ?? "-"}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: AppColors.primary,
                                            ),
                                      ),
                                    ],
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.lg),
                    ],
                  ),
                ),
    );
  }
}
