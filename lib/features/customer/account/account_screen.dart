import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/package_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/features/customer/packages/packages_screen.dart';
import 'package:netbill/shared/widgets/confirm_dialog.dart';
import 'package:netbill/shared/widgets/dialog_controller_scope.dart';
import 'package:netbill/shared/widgets/info_row.dart';
import 'package:netbill/shared/widgets/state_views.dart';
import 'package:netbill/shared/widgets/status_badge.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _loading = true;
  String? _error;
  InternetPackage? _activePackage;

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
      final packageRepo = context.read<PackageRepository>();
      await auth.refreshProfile();
      final pkgId = auth.customer?.paketId;
      final pkg = pkgId != null
          ? await packageRepo.getPackageById(pkgId)
          : null;
      if (!mounted) return;
      setState(() {
        _activePackage = pkg;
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

  Future<void> _showEditPhoneDialog() async {
    final auth = context.read<AuthProvider>();
    final customer = auth.customer;
    if (customer == null) return;

    final formKey = GlobalKey<FormState>();
    final phoneController = TextEditingController(text: customer.noHp);

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => DialogControllerScope(
        controllers: [phoneController],
        builder: (ctx) => AlertDialog(
          title: const Text('Ubah nomor HP'),
          content: Form(
            key: formKey,
            child: TextFormField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Nomor HP baru',
                hintText: 'Contoh: 081234567890',
              ),
              validator: AppValidators.phone,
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
                try {
                  await auth.updatePhone(phoneController.text);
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
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nomor HP berhasil diperbarui.')),
      );
    }
  }

  Future<void> _showChangePasswordDialog() async {
    final auth = context.read<AuthProvider>();
    final formKey = GlobalKey<FormState>();
    final currentCtrl = TextEditingController();
    final newCtrl = TextEditingController();
    final confirmCtrl = TextEditingController();

    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => DialogControllerScope(
        controllers: [currentCtrl, newCtrl, confirmCtrl],
        builder: (ctx) => AlertDialog(
          title: const Text('Ubah kata sandi'),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: currentCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Kata sandi saat ini',
                    ),
                    validator: (v) => AppValidators.requiredText(
                      v,
                      'Kata sandi saat ini',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: newCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Kata sandi baru',
                    ),
                    validator: AppValidators.password,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextFormField(
                    controller: confirmCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Ulangi kata sandi baru',
                    ),
                    validator: (v) {
                      if (v != newCtrl.text) {
                        return 'Konfirmasi kata sandi tidak sama';
                      }
                      return null;
                    },
                  ),
                ],
              ),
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
                try {
                  await auth.changePassword(
                    currentPassword: currentCtrl.text,
                    newPassword: newCtrl.text,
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
              child: const Text('Simpan sandi'),
            ),
          ],
        ),
      ),
    );

    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kata sandi berhasil diperbarui.')),
      );
    }
  }

  Future<void> _handleLogout() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Keluar dari akun?',
      message: 'Anda perlu masuk kembali untuk melihat tagihan dan layanan.',
      confirmLabel: 'Keluar',
      isDestructive: true,
    );
    if (confirmed && mounted) {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      if (!mounted) return;
      await context.read<AuthProvider>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final customer = context.watch<AuthProvider>().customer;

    return Column(
      children: [
        AppBar(primary: true, title: const Text('Akun Pelanggan')),
        Expanded(
          child: _loading
              ? const LoadingView()
              : _error != null
                  ? ErrorStateView(message: _error!, onRetry: _loadData)
                  : customer == null
                      ? const EmptyStateView(
                          icon: Icons.person_off_outlined,
                          title: 'Data pelanggan tidak ditemukan',
                        )
                      : RefreshIndicator(
                          onRefresh: _loadData,
                          child: ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.all(AppSpacing.screen),
                            children: [
                          // Ringkasan identitas
                          SurfaceSection(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            customer.nama,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleLarge,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            'Nomor Pelanggan: ${customer.nomorPelanggan}',
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    StatusBadge.service(
                                      customer.statusLayanan,
                                      compact: true,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: AppSpacing.md),
                                const Divider(),
                                InfoRow(
                                  label: 'Nomor HP',
                                  value: customer.noHp,
                                ),
                                const Divider(),
                                InfoRow(
                                  label: 'Alamat pemasangan',
                                  value: customer.alamatPemasangan,
                                ),
                                const Divider(),
                                InfoRow(
                                  label: 'Paket aktif',
                                  value: _activePackage != null
                                      ? '${_activePackage!.nama} (${AppFormatters.rupiah(_activePackage!.harga)}/bln)'
                                      : 'Belum terdaftar',
                                ),
                                const Divider(),
                                InfoRow(
                                  label: 'Perangkat / Router',
                                  value: (customer.nomorRouter != null &&
                                          customer.nomorRouter!.isNotEmpty)
                                      ? customer.nomorRouter!
                                      : 'Belum tercatat',
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: AppSpacing.screen),

                          // Daftar tindakan akun (baris & pembatas, bukan kartu bertumpuk)
                          SurfaceSection(
                            padding: EdgeInsets.zero,
                            child: Column(
                              children: [
                                ListTile(
                                  leading: const Icon(Icons.wifi_outlined),
                                  title: const Text('Paket & Layanan'),
                                  subtitle: const Text(
                                    'Lihat paket, ajukan upgrade/downgrade, atau pasang baru',
                                  ),
                                  trailing: const Icon(
                                    Icons.chevron_right_rounded,
                                  ),
                                  onTap: () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute<void>(
                                        builder: (_) => const PackagesScreen(),
                                      ),
                                    );
                                    _loadData();
                                  },
                                ),
                                const Divider(),
                                ListTile(
                                  leading: const Icon(Icons.phone_outlined),
                                  title: const Text('Ubah nomor HP'),
                                  subtitle: Text(customer.noHp),
                                  trailing: const Icon(
                                    Icons.chevron_right_rounded,
                                  ),
                                  onTap: _showEditPhoneDialog,
                                ),
                                const Divider(),
                                ListTile(
                                  leading: const Icon(Icons.lock_outline),
                                  title: const Text('Ubah kata sandi'),
                                  subtitle: const Text(
                                    'Perbarui kata sandi untuk masuk aplikasi',
                                  ),
                                  trailing: const Icon(
                                    Icons.chevron_right_rounded,
                                  ),
                                  onTap: _showChangePasswordDialog,
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: AppSpacing.lg),

                          OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.error,
                              side: BorderSide(
                                color: AppColors.error.withValues(alpha: 0.4),
                              ),
                            ),
                            onPressed: _handleLogout,
                            icon: const Icon(Icons.logout_rounded, size: 18),
                            label: const Text('Keluar dari akun'),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                        ],
                      ),
                    ),
        ),
      ],
    );
  }
}
