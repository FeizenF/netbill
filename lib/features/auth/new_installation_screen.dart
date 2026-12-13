import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/package_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/shared/widgets/confirm_dialog.dart';
import 'package:netbill/shared/widgets/info_row.dart';
import 'package:netbill/shared/widgets/state_views.dart';

/// Layar pengajuan pemasangan internet baru.
/// Dapat diakses baik sebelum memiliki akun (dari layar Masuk) maupun dari menu Paket pelanggan.
class NewInstallationScreen extends StatefulWidget {
  const NewInstallationScreen({super.key, this.initialPackageId});

  final int? initialPackageId;

  @override
  State<NewInstallationScreen> createState() => _NewInstallationScreenState();
}

class _NewInstallationScreenState extends State<NewInstallationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _notesController = TextEditingController();

  List<InternetPackage> _packages = [];
  int? _selectedPackageId;
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedPackageId = widget.initialPackageId;
    final customer = context.read<AuthProvider>().customer;
    if (customer != null) {
      _nameController.text = customer.nama;
      _phoneController.text = customer.noHp;
      _addressController.text = customer.alamatPemasangan;
    }
    _loadPackages();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadPackages() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<PackageRepository>();
      final list = await repo.getPackages(onlyActive: true);
      if (!mounted) return;
      setState(() {
        _packages = list;
        if (_selectedPackageId == null && list.isNotEmpty) {
          _selectedPackageId = list.first.id;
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

  InternetPackage? get _selectedPackage {
    for (final p in _packages) {
      if (p.id == _selectedPackageId) return p;
    }
    return null;
  }

  Future<void> _submit() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final pkg = _selectedPackage;
    if (pkg == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih paket internet terlebih dahulu.')),
      );
      return;
    }

    final confirmed = await showConfirmDialog(
      context,
      title: 'Kirim pengajuan pemasangan?',
      message:
          'Paket ${pkg.nama} (${AppFormatters.rupiah(pkg.harga)}/bulan) dengan biaya pemasangan ${AppFormatters.rupiah(pkg.biayaPasang)}. Admin akan menghubungi Anda untuk jadwal survei.',
      confirmLabel: 'Kirim pengajuan',
    );
    if (!confirmed || !mounted) return;

    setState(() => _submitting = true);
    try {
      final auth = context.read<AuthProvider>();
      final repo = context.read<PackageRepository>();
      await repo.submitInstallationRequest(
        customerId: auth.customer?.id,
        namaPemohon: _nameController.text,
        noHp: _phoneController.text,
        alamatPemasangan: _addressController.text,
        paketId: pkg.id,
        catatan: _notesController.text,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Pengajuan pemasangan berhasil dikirim. Admin akan segera menghubungi Anda.',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengirim pengajuan: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengajuan Pemasangan Baru')),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _loadPackages)
              : _packages.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.wifi_tethering_off_rounded,
                      title: 'Belum ada paket tersedia',
                      subtitle:
                          'Saat ini belum ada paket internet aktif yang dapat diajukan.',
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.screen),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SurfaceSection(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Pilih paket internet',
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: AppSpacing.md),
                                  DropdownButtonFormField<int>(
                                    initialValue: _selectedPackageId,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Paket pilihan',
                                    ),
                                    items: _packages
                                        .map(
                                          (pkg) => DropdownMenuItem<int>(
                                            value: pkg.id,
                                            child: Text(
                                              '${pkg.nama} — ${AppFormatters.rupiah(pkg.harga)}/bln',
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        )
                                        .toList(),
                                    onChanged: (value) => setState(
                                      () => _selectedPackageId = value,
                                    ),
                                  ),
                                  if (_selectedPackage != null) ...[
                                    const SizedBox(height: AppSpacing.md),
                                    const Divider(),
                                    InfoRow(
                                      label: 'Kecepatan',
                                      value: _selectedPackage!.kecepatan,
                                    ),
                                    const Divider(),
                                    InfoRow(
                                      label: 'Biaya bulanan',
                                      value: AppFormatters.rupiah(
                                        _selectedPackage!.harga,
                                      ),
                                    ),
                                    const Divider(),
                                    InfoRow(
                                      label: 'Biaya pemasangan',
                                      value: AppFormatters.rupiah(
                                        _selectedPackage!.biayaPasang,
                                      ),
                                      valueColor: AppColors.primary,
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.screen),
                            SurfaceSection(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Data lokasi pemasangan',
                                    style:
                                        Theme.of(context).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: AppSpacing.screen),
                                  TextFormField(
                                    controller: _nameController,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Nama lengkap',
                                    ),
                                    validator: (v) => AppValidators.requiredText(
                                      v,
                                      'Nama lengkap',
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.screen),
                                  TextFormField(
                                    controller: _phoneController,
                                    keyboardType: TextInputType.phone,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Nomor HP / WhatsApp aktif',
                                      hintText: 'Contoh: 081234567890',
                                    ),
                                    validator: AppValidators.phone,
                                  ),
                                  const SizedBox(height: AppSpacing.screen),
                                  TextFormField(
                                    controller: _addressController,
                                    maxLines: 3,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'Alamat lengkap pemasangan',
                                      hintText:
                                          'Nama jalan, nomor rumah, RT/RW, patokan',
                                    ),
                                    validator: (v) => AppValidators.requiredText(
                                      v,
                                      'Alamat pemasangan',
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.screen),
                                  TextFormField(
                                    controller: _notesController,
                                    maxLines: 2,
                                    decoration: const InputDecoration(
                                      labelText: 'Catatan tambahan (opsional)',
                                      hintText:
                                          'Mis. waktu yang nyaman untuk survei teknisi',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            FilledButton(
                              onPressed: _submitting ? null : _submit,
                              child: _submitting
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Kirim pengajuan pemasangan'),
                            ),
                            const SizedBox(height: AppSpacing.lg),
                          ],
                        ),
                      ),
                    ),
    );
  }
}
