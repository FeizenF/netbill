import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/customer_repository.dart';
import 'package:netbill/data/repositories/package_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/shared/widgets/confirm_dialog.dart';
import 'package:netbill/shared/widgets/dialog_controller_scope.dart';
import 'package:netbill/shared/widgets/state_views.dart';
import 'package:netbill/shared/widgets/status_badge.dart';

class AdminCustomersScreen extends StatefulWidget {
  const AdminCustomersScreen({super.key});

  @override
  State<AdminCustomersScreen> createState() => _AdminCustomersScreenState();
}

class _AdminCustomersScreenState extends State<AdminCustomersScreen> {
  bool _loading = true;
  String? _error;
  String _search = '';

  List<Customer> _customers = [];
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
      final auth = context.read<AuthProvider>();
      final custRepo = context.read<CustomerRepository>();
      final pkgRepo = context.read<PackageRepository>();
      final results = await Future.wait([
        custRepo.getAllCustomers(requestingRole: auth.user!.role),
        pkgRepo.getPackages(onlyActive: false),
      ]);
      if (!mounted) return;
      setState(() {
        _customers = results[0] as List<Customer>;
        _packages = results[1] as List<InternetPackage>;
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

  String _packageName(int? id) {
    for (final p in _packages) {
      if (p.id == id) return p.nama;
    }
    return 'Belum dipilih';
  }

  Future<void> _openCustomerForm({Customer? existing}) async {
    final custRepo = context.read<CustomerRepository>();
    final auth = context.read<AuthProvider>();

    final defaultNum = existing?.nomorPelanggan ??
        await custRepo.generateNextCustomerNumber();
    if (!mounted) return;

    final formKey = GlobalKey<FormState>();
    final numberCtrl = TextEditingController(text: defaultNum);
    final nameCtrl = TextEditingController(text: existing?.nama ?? '');
    final phoneCtrl = TextEditingController(text: existing?.noHp ?? '');
    final addressCtrl =
        TextEditingController(text: existing?.alamatPemasangan ?? '');
    final routerCtrl = TextEditingController(text: existing?.nomorRouter ?? '');
    final passwordCtrl = TextEditingController();

    int? selectedPkgId =
        existing?.paketId ?? (_packages.isNotEmpty ? _packages.first.id : null);
    int selectedStatus = existing?.statusLayanan ?? ServiceStatus.active;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => DialogControllerScope(
        controllers: [
          numberCtrl,
          nameCtrl,
          phoneCtrl,
          addressCtrl,
          routerCtrl,
          passwordCtrl,
        ],
        builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null ? 'Tambah Pelanggan' : 'Ubah Data Pelanggan',
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: numberCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nomor Pelanggan',
                    ),
                    validator: (v) =>
                        AppValidators.requiredText(v, 'Nomor pelanggan'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Nama Lengkap'),
                    validator: (v) => AppValidators.requiredText(v, 'Nama'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Nomor HP (dipakai untuk login)',
                    ),
                    validator: AppValidators.phone,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: addressCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Alamat Pemasangan',
                    ),
                    validator: (v) =>
                        AppValidators.requiredText(v, 'Alamat pemasangan'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: routerCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Info Router / ONT (opsional)',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int?>(
                    initialValue: selectedPkgId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Paket Internet'),
                    items: _packages
                        .map(
                          (p) => DropdownMenuItem<int?>(
                            value: p.id,
                            child: Text(
                              '${p.nama}${p.isActive ? "" : " (Nonaktif)"}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setDialogState(() => selectedPkgId = v),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    initialValue: selectedStatus,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Status Layanan',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: ServiceStatus.active,
                        child: Text('Aktif'),
                      ),
                      DropdownMenuItem(
                        value: ServiceStatus.isolated,
                        child: Text('Terisolir'),
                      ),
                      DropdownMenuItem(
                        value: ServiceStatus.discontinued,
                        child: Text('Berhenti'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => selectedStatus = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: passwordCtrl,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: existing == null
                          ? 'Kata Sandi Awal'
                          : 'Reset Kata Sandi (kosongkan jika tetap)',
                    ),
                    validator: (v) {
                      if (existing == null) return AppValidators.password(v);
                      if (v != null && v.isNotEmpty && v.length < 6) {
                        return 'Minimal 6 karakter';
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
                  if (existing == null) {
                    await custRepo.createCustomer(
                      adminUserId: auth.user!.id,
                      requestingRole: auth.user!.role,
                      nomorPelanggan: numberCtrl.text,
                      nama: nameCtrl.text,
                      noHp: phoneCtrl.text,
                      alamatPemasangan: addressCtrl.text,
                      nomorRouter: routerCtrl.text,
                      paketId: selectedPkgId,
                      initialPassword: passwordCtrl.text,
                      statusLayanan: selectedStatus,
                    );
                  } else {
                    await custRepo.updateCustomer(
                      adminUserId: auth.user!.id,
                      requestingRole: auth.user!.role,
                      customer: existing.copyWith(
                        nomorPelanggan: numberCtrl.text,
                        nama: nameCtrl.text,
                        noHp: phoneCtrl.text,
                        alamatPemasangan: addressCtrl.text,
                        nomorRouter: routerCtrl.text,
                        paketId: selectedPkgId,
                        statusLayanan: selectedStatus,
                      ),
                      newPassword: passwordCtrl.text.isEmpty
                          ? null
                          : passwordCtrl.text,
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
      ),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Data pelanggan disimpan.')),
      );
      _loadData();
    }
  }

  Future<void> _quickChangeStatus(Customer customer, int newStatus) async {
    final label = ServiceStatus.label(newStatus);
    final confirmed = await showConfirmDialog(
      context,
      title: 'Ubah status ke $label?',
      message:
          'Status layanan ${customer.nama} (${customer.nomorPelanggan}) akan diubah menjadi $label dan pelanggan akan menerima notifikasi.',
      confirmLabel: 'Ubah status',
      isDestructive: newStatus != ServiceStatus.active,
    );
    if (!confirmed || !mounted) return;

    try {
      final auth = context.read<AuthProvider>();
      await context.read<CustomerRepository>().updateServiceStatus(
            adminUserId: auth.user!.id,
            requestingRole: auth.user!.role,
            customerId: customer.id,
            newStatus: newStatus,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status ${customer.nama} diubah ke $label.')),
      );
      _loadData();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengubah status: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.trim().toLowerCase();
    final filtered = query.isEmpty
        ? _customers
        : _customers.where((c) {
            return c.nama.toLowerCase().contains(query) ||
                c.nomorPelanggan.toLowerCase().contains(query) ||
                c.noHp.toLowerCase().contains(query);
          }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Pelanggan')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCustomerForm(),
        icon: const Icon(Icons.person_add_outlined),
        label: const Text('Tambah'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Cari nama, nomor pelanggan, atau HP...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _search = v),
            ),
          ),
          const Divider(),
          Expanded(
            child: _loading
                ? const LoadingView()
                : _error != null
                    ? ErrorStateView(message: _error!, onRetry: _loadData)
                    : filtered.isEmpty
                        ? const EmptyStateView(
                            icon: Icons.people_outline,
                            title: 'Belum ada pelanggan',
                          )
                        : RefreshIndicator(
                            onRefresh: _loadData,
                            child: ListView.separated(
                              itemCount: filtered.length,
                              separatorBuilder: (_, _) => const Divider(),
                              itemBuilder: (context, index) {
                                final cust = filtered[index];
                                return ListTile(
                                  title: Text(
                                    '${cust.nama} (${cust.nomorPelanggan})',
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${cust.noHp} • ${_packageName(cust.paketId)}',
                                      ),
                                      Text(
                                        cust.alamatPemasangan,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      const SizedBox(height: 4),
                                      StatusBadge.service(
                                        cust.statusLayanan,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                  isThreeLine: true,
                                  trailing: PopupMenuButton<String>(
                                    onSelected: (action) {
                                      if (action == 'edit') {
                                        _openCustomerForm(existing: cust);
                                      } else if (action == 'active') {
                                        _quickChangeStatus(
                                          cust,
                                          ServiceStatus.active,
                                        );
                                      } else if (action == 'isolate') {
                                        _quickChangeStatus(
                                          cust,
                                          ServiceStatus.isolated,
                                        );
                                      } else if (action == 'stop') {
                                        _quickChangeStatus(
                                          cust,
                                          ServiceStatus.discontinued,
                                        );
                                      }
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Ubah data / sandi'),
                                      ),
                                      PopupMenuItem(
                                        value: 'active',
                                        child: Text('Set status: Aktif'),
                                      ),
                                      PopupMenuItem(
                                        value: 'isolate',
                                        child: Text('Isolir layanan'),
                                      ),
                                      PopupMenuItem(
                                        value: 'stop',
                                        child: Text('Set status: Berhenti'),
                                      ),
                                    ],
                                  ),
                                  onTap: () => _openCustomerForm(existing: cust),
                                );
                              },
                            ),
                          ),
          ),
        ],
      ),
    );
  }
}
