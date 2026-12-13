import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/complaint_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/shared/widgets/dialog_controller_scope.dart';
import 'package:netbill/shared/widgets/image_preview_sheet.dart';
import 'package:netbill/shared/widgets/state_views.dart';
import 'package:netbill/shared/widgets/status_badge.dart';

class AdminComplaintsScreen extends StatefulWidget {
  const AdminComplaintsScreen({super.key});

  @override
  State<AdminComplaintsScreen> createState() => _AdminComplaintsScreenState();
}

class _AdminComplaintsScreenState extends State<AdminComplaintsScreen> {
  bool _loading = true;
  String? _error;
  int? _statusFilter;
  List<ComplaintWithCustomer> _items = [];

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
      final list = await context.read<ComplaintRepository>().getAllComplaints(
            requestingRole: auth.user!.role,
            statusFilter: _statusFilter,
          );
      if (!mounted) return;
      setState(() {
        _items = list;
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

  Future<void> _openUpdateDialog(ComplaintWithCustomer item) async {
    final c = item.complaint;
    int selectedStatus = c.status;
    final techCtrl = TextEditingController(text: c.teknisi ?? '');
    final scheduleCtrl = TextEditingController(text: c.jadwalDatang ?? '');
    final responseCtrl = TextEditingController(text: c.adminResponse ?? '');

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => DialogControllerScope(
        controllers: [techCtrl, scheduleCtrl, responseCtrl],
        builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('Tindaklanjuti #${c.id}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${item.customer.nama} (${item.customer.nomorPelanggan})',
                  style: Theme.of(ctx).textTheme.titleSmall,
                ),
                Text(
                  '${c.kategori}: ${c.keterangan}',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<int>(
                  initialValue: selectedStatus,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: const [
                    DropdownMenuItem(
                      value: ComplaintStatus.received,
                      child: Text('Diterima'),
                    ),
                    DropdownMenuItem(
                      value: ComplaintStatus.inProgress,
                      child: Text('Diproses'),
                    ),
                    DropdownMenuItem(
                      value: ComplaintStatus.resolved,
                      child: Text('Selesai'),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setDialogState(() => selectedStatus = v);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: techCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nama Teknisi (opsional)',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: scheduleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Jadwal Kunjungan (opsional)',
                    hintText: 'Contoh: Besok, 10.00 - 12.00 WIB',
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: responseCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Tanggapan Admin',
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
                await context.read<ComplaintRepository>().updateComplaint(
                      adminUserId: auth.user!.id,
                      requestingRole: auth.user!.role,
                      complaintId: c.id,
                      status: selectedStatus,
                      teknisi: techCtrl.text,
                      jadwalDatang: scheduleCtrl.text,
                      adminResponse: responseCtrl.text,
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
        const SnackBar(content: Text('Status pengaduan diperbarui.')),
      );
      _loadData();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola Pengaduan')),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                _filterChip('Semua', null),
                const SizedBox(width: 8),
                _filterChip('Diterima', ComplaintStatus.received),
                const SizedBox(width: 8),
                _filterChip('Diproses', ComplaintStatus.inProgress),
                const SizedBox(width: 8),
                _filterChip('Selesai', ComplaintStatus.resolved),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: _loading
                ? const LoadingView()
                : _error != null
                    ? ErrorStateView(message: _error!, onRetry: _loadData)
                    : _items.isEmpty
                        ? const EmptyStateView(
                            icon: Icons.support_agent_outlined,
                            title: 'Belum ada pengaduan',
                          )
                        : RefreshIndicator(
                            onRefresh: _loadData,
                            child: ListView.separated(
                              itemCount: _items.length,
                              separatorBuilder: (_, _) => const Divider(),
                              itemBuilder: (context, index) {
                                final item = _items[index];
                                final c = item.complaint;
                                final hasPhoto = c.fotoPath != null &&
                                    File(c.fotoPath!).existsSync();
                                return ListTile(
                                  title: Text(
                                    '${item.customer.nama} — ${c.kategori}',
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(c.keterangan),
                                      Text(
                                        'Dilaporkan ${AppFormatters.dateTime(c.createdAt)}'
                                        '${c.teknisi != null ? " • Teknisi: ${c.teknisi}" : ""}',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall,
                                      ),
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 8,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          StatusBadge.complaint(
                                            c.status,
                                            compact: true,
                                          ),
                                          if (hasPhoto)
                                            TextButton(
                                              onPressed: () =>
                                                  showLocalImagePreview(
                                                context,
                                                imagePath: c.fotoPath!,
                                                title: 'Foto Pengaduan #${c.id}',
                                              ),
                                              child: const Text('Lihat foto'),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                  trailing: const Icon(Icons.edit_outlined),
                                  onTap: () => _openUpdateDialog(item),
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
