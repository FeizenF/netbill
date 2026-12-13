import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/services/local_image_storage.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/notification_repository.dart';
import 'package:netbill/data/repositories/settings_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/shared/widgets/confirm_dialog.dart';
import 'package:netbill/shared/widgets/dialog_controller_scope.dart';
import 'package:netbill/shared/widgets/image_preview_sheet.dart';
import 'package:netbill/shared/widgets/state_views.dart';

class AdminSettingsScreen extends StatefulWidget {
  const AdminSettingsScreen({super.key});

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  final _settingsFormKey = GlobalKey<FormState>();
  final _announcementFormKey = GlobalKey<FormState>();

  final _ispNameCtrl = TextEditingController();
  final _waCtrl = TextEditingController();
  final _defaultRejectCtrl = TextEditingController();
  final _dueDayCtrl = TextEditingController();

  final _annTitleCtrl = TextEditingController();
  final _annMsgCtrl = TextEditingController();

  final _picker = ImagePicker();
  final _storage = LocalImageStorage();

  bool _loading = true;
  bool _savingSettings = false;
  bool _sendingAnnouncement = false;
  String? _error;
  List<PaymentMethod> _methods = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _ispNameCtrl.dispose();
    _waCtrl.dispose();
    _defaultRejectCtrl.dispose();
    _dueDayCtrl.dispose();
    _annTitleCtrl.dispose();
    _annMsgCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = context.read<SettingsRepository>();
      final results = await Future.wait([
        repo.getSettings(),
        repo.getPaymentMethods(onlyActive: false),
      ]);
      final settings = results[0] as AppSettings;
      final methods = results[1] as List<PaymentMethod>;

      _ispNameCtrl.text = settings.namaIsp;
      _waCtrl.text = settings.whatsappNumber;
      _defaultRejectCtrl.text = settings.alasanPenolakanDefault;
      _dueDayCtrl.text = settings.tanggalJatuhTempo.toString();

      if (!mounted) return;
      setState(() {
        _methods = methods;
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

  Future<void> _saveSettings() async {
    if (_savingSettings) return;
    if (!_settingsFormKey.currentState!.validate()) return;

    setState(() => _savingSettings = true);
    try {
      final auth = context.read<AuthProvider>();
      final dueDay = int.parse(_dueDayCtrl.text.trim());
      await context.read<SettingsRepository>().updateSettings(
            adminUserId: auth.user!.id,
            requestingRole: auth.user!.role,
            namaIsp: _ispNameCtrl.text,
            whatsappNumber: _waCtrl.text,
            alasanPenolakanDefault: _defaultRejectCtrl.text,
            tanggalJatuhTempo: dueDay,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengaturan berhasil disimpan.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _savingSettings = false);
    }
  }

  Future<void> _sendAnnouncement() async {
    if (_sendingAnnouncement) return;
    if (!_announcementFormKey.currentState!.validate()) return;

    final confirmed = await showConfirmDialog(
      context,
      title: 'Kirim pengumuman lokal?',
      message:
          'Pengumuman akan masuk ke pusat notifikasi seluruh pelanggan di perangkat ini.',
      confirmLabel: 'Kirim pengumuman',
    );
    if (!confirmed || !mounted) return;

    setState(() => _sendingAnnouncement = true);
    try {
      final auth = context.read<AuthProvider>();
      final count =
          await context.read<NotificationRepository>().broadcastAnnouncement(
                adminUserId: auth.user!.id,
                requestingRole: auth.user!.role,
                title: _annTitleCtrl.text,
                message: _annMsgCtrl.text,
              );
      _annTitleCtrl.clear();
      _annMsgCtrl.clear();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Pengumuman dikirim ke $count pelanggan.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _sendingAnnouncement = false);
    }
  }

  Future<void> _openPaymentMethodForm({PaymentMethod? existing}) async {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: existing?.nama ?? '');
    final accountCtrl =
        TextEditingController(text: existing?.nomorRekening ?? '');
    final holderCtrl = TextEditingController(text: existing?.atasNama ?? '');
    String tipe = existing?.tipe ?? PaymentMethodType.bank;
    String? qrisPath = existing?.gambarQris;

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => DialogControllerScope(
        controllers: [nameCtrl, accountCtrl, holderCtrl],
        builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(
            existing == null
                ? 'Tambah Rekening / QRIS'
                : 'Ubah Rekening / QRIS',
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    initialValue: tipe,
                    decoration: const InputDecoration(labelText: 'Jenis'),
                    items: const [
                      DropdownMenuItem(
                        value: PaymentMethodType.bank,
                        child: Text('Transfer Bank'),
                      ),
                      DropdownMenuItem(
                        value: PaymentMethodType.qris,
                        child: Text('QRIS'),
                      ),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => tipe = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Bank / QRIS',
                      hintText: 'Contoh: Bank BCA atau QRIS NetBill',
                    ),
                    validator: (v) =>
                        AppValidators.requiredText(v, 'Nama metode'),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: accountCtrl,
                    decoration: InputDecoration(
                      labelText: tipe == PaymentMethodType.qris
                          ? 'NMID / Kode QRIS (opsional)'
                          : 'Nomor Rekening',
                    ),
                    validator: (v) {
                      if (tipe == PaymentMethodType.bank) {
                        return AppValidators.requiredText(v, 'Nomor rekening');
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: holderCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Atas Nama',
                    ),
                  ),
                  if (tipe == PaymentMethodType.qris) ...[
                    const SizedBox(height: 12),
                    if (qrisPath != null && File(qrisPath!).existsSync())
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Image.file(
                          File(qrisPath!),
                          height: 120,
                          fit: BoxFit.contain,
                        ),
                      ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        final xfile = await _picker.pickImage(
                          source: ImageSource.gallery,
                          imageQuality: 85,
                        );
                        if (xfile == null) return;
                        final savedPath = await _storage.saveImage(
                          sourceFile: File(xfile.path),
                          category: 'qris',
                        );
                        setDialogState(() => qrisPath = savedPath);
                      },
                      icon: const Icon(Icons.qr_code_2_outlined, size: 18),
                      label: Text(
                        qrisPath == null
                            ? 'Pilih gambar QRIS'
                            : 'Ganti gambar QRIS',
                      ),
                    ),
                  ],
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
                final repo = context.read<SettingsRepository>();
                if (existing == null) {
                  await repo.createPaymentMethod(
                    adminUserId: auth.user!.id,
                    requestingRole: auth.user!.role,
                    nama: nameCtrl.text,
                    tipe: tipe,
                    nomorRekening: accountCtrl.text,
                    atasNama: holderCtrl.text,
                    gambarQris: qrisPath,
                  );
                } else {
                  await repo.updatePaymentMethod(
                    adminUserId: auth.user!.id,
                    requestingRole: auth.user!.role,
                    method: PaymentMethod(
                      id: existing.id,
                      nama: nameCtrl.text.trim(),
                      tipe: tipe,
                      nomorRekening: accountCtrl.text.trim().isEmpty
                          ? null
                          : accountCtrl.text.trim(),
                      atasNama: holderCtrl.text.trim().isEmpty
                          ? null
                          : holderCtrl.text.trim(),
                      gambarQris: qrisPath,
                      isActive: existing.isActive,
                      createdAt: existing.createdAt,
                    ),
                  );
                }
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
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan & Pengumuman')),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _loadData)
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    // 1. Pengaturan umum
                    Text(
                      'Pengaturan Umum',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Form(
                      key: _settingsFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _ispNameCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Nama Layanan / RT/RW Net',
                            ),
                            validator: (v) => AppValidators.requiredText(
                              v,
                              'Nama layanan',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _waCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              labelText: 'Nomor WhatsApp Admin',
                            ),
                            validator: AppValidators.phone,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _dueDayCtrl,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                              labelText: 'Tanggal Jatuh Tempo Bulanan (1-28)',
                            ),
                            validator: (v) {
                              final parsed = int.tryParse((v ?? '').trim());
                              if (parsed == null || parsed < 1 || parsed > 28) {
                                return 'Masukkan angka antara 1 sampai 28';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _defaultRejectCtrl,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Alasan Penolakan Default',
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: _savingSettings ? null : _saveSettings,
                            child: const Text('Simpan pengaturan'),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 16),

                    // 2. Rekening Bank & QRIS
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Rekening Bank & QRIS',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _openPaymentMethodForm(),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Tambah'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ..._methods.map((m) {
                      final hasQris =
                          m.gambarQris != null && File(m.gambarQris!).existsSync();
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(m.nama),
                        subtitle: Text(
                          '${m.nomorRekening ?? "Tanpa nomor"}'
                          '${m.atasNama != null ? " • a.n. ${m.atasNama}" : ""}',
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (hasQris)
                              IconButton(
                                tooltip: 'Lihat QRIS',
                                onPressed: () => showLocalImagePreview(
                                  context,
                                  imagePath: m.gambarQris!,
                                  title: m.nama,
                                ),
                                icon: const Icon(Icons.qr_code_2),
                              ),
                            Switch(
                              value: m.isActive,
                              onChanged: (v) async {
                                final auth = context.read<AuthProvider>();
                                await context
                                    .read<SettingsRepository>()
                                    .togglePaymentMethod(
                                      adminUserId: auth.user!.id,
                                      requestingRole: auth.user!.role,
                                      id: m.id,
                                      isActive: v,
                                    );
                                _loadData();
                              },
                            ),
                          ],
                        ),
                        onTap: () => _openPaymentMethodForm(existing: m),
                      );
                    }),

                    const SizedBox(height: 24),
                    const Divider(),
                    const SizedBox(height: 16),

                    // 3. Pengumuman lokal
                    Text(
                      'Kirim Pengumuman Lokal',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Form(
                      key: _announcementFormKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _annTitleCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Judul Pengumuman',
                              hintText: 'Contoh: Pemeliharaan Jaringan Malam Ini',
                            ),
                            validator: (v) => AppValidators.requiredText(
                              v,
                              'Judul pengumuman',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _annMsgCtrl,
                            maxLines: 3,
                            decoration: const InputDecoration(
                              labelText: 'Isi Pengumuman',
                            ),
                            validator: (v) => AppValidators.requiredText(
                              v,
                              'Isi pengumuman',
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed:
                                _sendingAnnouncement ? null : _sendAnnouncement,
                            child: const Text('Kirim pengumuman ke pelanggan'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
    );
  }
}
