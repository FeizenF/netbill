import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/package_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/shared/widgets/dialog_controller_scope.dart';
import 'package:netbill/shared/widgets/state_views.dart';

class AdminPackagesScreen extends StatefulWidget {
  const AdminPackagesScreen({super.key});

  @override
  State<AdminPackagesScreen> createState() => _AdminPackagesScreenState();
}

class _AdminPackagesScreenState extends State<AdminPackagesScreen> {
  bool _loading = true;
  String? _error;
  List<InternetPackage> _packages = [];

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
      final list = await context
          .read<PackageRepository>()
          .getPackages(onlyActive: false);
      if (!mounted) return;
      setState(() {
        _packages = list;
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

  Future<void> _openPackageForm({InternetPackage? existing}) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.nama ?? '');
    final speedCtrl = TextEditingController(text: existing?.kecepatan ?? '');
    final priceCtrl =
        TextEditingController(text: existing?.harga.toString() ?? '');
    final installFeeCtrl = TextEditingController(
      text: (existing?.biayaPasang ?? 150000).toString(),
    );
    final orderCtrl =
        TextEditingController(text: (existing?.urutan ?? _packages.length + 1).toString());

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => DialogControllerScope(
        controllers: [
          nameCtrl,
          speedCtrl,
          priceCtrl,
          installFeeCtrl,
          orderCtrl,
        ],
        builder: (ctx) => AlertDialog(
        title: Text(existing == null ? 'Tambah Paket' : 'Ubah Paket'),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Paket',
                    hintText: 'Contoh: Rumahan 10 Mbps',
                  ),
                  validator: (v) => AppValidators.requiredText(v, 'Nama paket'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: speedCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Kecepatan',
                    hintText: 'Contoh: 10 Mbps',
                  ),
                  validator: (v) => AppValidators.requiredText(v, 'Kecepatan'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: priceCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Harga Bulanan (Rupiah)',
                  ),
                  validator: (v) => AppValidators.positiveInt(v, 'Harga'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: installFeeCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Biaya Pemasangan (Rupiah)',
                  ),
                  validator: (v) =>
                      AppValidators.nonNegativeInt(v, 'Biaya pemasangan'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: orderCtrl,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Urutan Tampil'),
                  validator: (v) => AppValidators.nonNegativeInt(v, 'Urutan'),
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
              final auth = context.read<AuthProvider>();
              final repo = context.read<PackageRepository>();
              final harga = int.parse(
                priceCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
              );
              final biayaPasang = int.parse(
                installFeeCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
              );
              final urutan = int.parse(
                orderCtrl.text.replaceAll(RegExp(r'[^0-9]'), ''),
              );
              try {
                if (existing == null) {
                  await repo.createPackage(
                    adminUserId: auth.user!.id,
                    requestingRole: auth.user!.role,
                    nama: nameCtrl.text,
                    kecepatan: speedCtrl.text,
                    harga: harga,
                    biayaPasang: biayaPasang,
                    urutan: urutan,
                  );
                } else {
                  await repo.updatePackage(
                    adminUserId: auth.user!.id,
                    requestingRole: auth.user!.role,
                    pkg: existing.copyWith(
                      nama: nameCtrl.text.trim(),
                      kecepatan: speedCtrl.text.trim(),
                      harga: harga,
                      biayaPasang: biayaPasang,
                      urutan: urutan,
                    ),
                  );
                }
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
        const SnackBar(content: Text('Paket berhasil disimpan.')),
      );
      _loadData();
    }
  }

  Future<void> _toggleActive(InternetPackage pkg, bool value) async {
    final auth = context.read<AuthProvider>();
    await context.read<PackageRepository>().togglePackageActive(
          adminUserId: auth.user!.id,
          requestingRole: auth.user!.role,
          packageId: pkg.id,
          isActive: value,
        );
    _loadData();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Paket Internet')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openPackageForm(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Paket'),
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _loadData)
              : _packages.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.wifi_tethering_off,
                      title: 'Belum ada paket',
                    )
                  : RefreshIndicator(
                      onRefresh: _loadData,
                      child: ListView.separated(
                        itemCount: _packages.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (context, index) {
                          final pkg = _packages[index];
                          return ListTile(
                            title: Text('${pkg.nama} (${pkg.kecepatan})'),
                            subtitle: Text(
                              '${AppFormatters.rupiah(pkg.harga)}/bln • Pasang ${AppFormatters.rupiah(pkg.biayaPasang)}'
                              '${pkg.isActive ? "" : " • Nonaktif"}',
                            ),
                            trailing: Switch(
                              value: pkg.isActive,
                              onChanged: (v) => _toggleActive(pkg, v),
                            ),
                            onTap: () => _openPackageForm(existing: pkg),
                          );
                        },
                      ),
                    ),
    );
  }
}
