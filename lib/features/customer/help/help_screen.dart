import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/services/whatsapp_service.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/complaint_repository.dart';
import 'package:netbill/data/repositories/settings_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/features/customer/help/complaint_form_screen.dart';
import 'package:netbill/shared/widgets/image_preview_sheet.dart';
import 'package:netbill/shared/widgets/info_row.dart';
import 'package:netbill/shared/widgets/state_views.dart';
import 'package:netbill/shared/widgets/status_badge.dart';

class HelpScreen extends StatefulWidget {
  const HelpScreen({super.key});

  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  bool _loading = true;
  String? _error;
  List<Complaint> _complaints = [];
  AppSettings? _settings;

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
      final user = auth.user;
      final customer = auth.customer;
      if (user == null || customer == null) {
        throw const FormatException('Data pelanggan tidak ditemukan.');
      }

      final complaintRepo = context.read<ComplaintRepository>();
      final settingsRepo = context.read<SettingsRepository>();

      final results = await Future.wait([
        complaintRepo.getCustomerComplaints(
          requestingUserId: user.id,
          requestingRole: user.role,
          customerId: customer.id,
        ),
        settingsRepo.getSettings(),
      ]);

      if (!mounted) return;
      setState(() {
        _complaints = results[0] as List<Complaint>;
        _settings = results[1] as AppSettings;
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

  Future<void> _openCreateComplaint() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const ComplaintFormScreen()),
    );
    if (created == true) {
      _loadData();
    }
  }

  Future<void> _contactWhatsApp() async {
    final settings = _settings ??
        await context.read<SettingsRepository>().getSettings();
    if (!mounted) return;
    final customer = context.read<AuthProvider>().customer;
    final msg =
        'Halo Admin ${settings.namaIsp}, saya ${customer?.nama ?? "pelanggan"} (ID: ${customer?.nomorPelanggan ?? "-"}). Saya membutuhkan bantuan terkait layanan internet saya.';
    final launched = await WhatsAppService.openChat(
      phoneNumber: settings.whatsappNumber,
      message: msg,
    );
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Tidak dapat membuka WhatsApp. Hubungi admin di ${settings.whatsappNumber}.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        AppBar(primary: true, title: const Text('Bantuan & Pengaduan')),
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
                      // Aksi utama bantuan
                      SurfaceSection(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'Mengalami gangguan internet?',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            Text(
                              'Laporkan kendala Anda agar teknisi dapat segera memeriksa jaringan.',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                            const SizedBox(height: AppSpacing.screen),
                            FilledButton.icon(
                              onPressed: _openCreateComplaint,
                              icon: const Icon(
                                Icons.report_problem_outlined,
                                size: 18,
                              ),
                              label: const Text('Laporkan gangguan'),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            OutlinedButton.icon(
                              onPressed: _contactWhatsApp,
                              icon: const Icon(Icons.chat_outlined, size: 18),
                              label: Text(
                                'Hubungi admin via WhatsApp'
                                '${_settings != null ? " (${_settings!.whatsappNumber})" : ""}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      Text(
                        'Riwayat laporan gangguan',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: AppSpacing.sm),

                      if (_complaints.isEmpty)
                        const SurfaceSection(
                          child: EmptyStateView(
                            icon: Icons.support_agent_outlined,
                            title: 'Belum ada laporan gangguan',
                            subtitle:
                                'Laporan yang Anda kirim beserta jadwal teknisi akan tampil di sini.',
                          ),
                        )
                      else
                        SurfaceSection(
                          padding: EdgeInsets.zero,
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _complaints.length,
                            separatorBuilder: (_, _) => const Divider(),
                            itemBuilder: (context, index) {
                              final item = _complaints[index];
                              final hasPhoto = item.fotoPath != null &&
                                  File(item.fotoPath!).existsSync();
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
                                          child: Text(
                                            item.kategori,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleSmall,
                                          ),
                                        ),
                                        const SizedBox(width: AppSpacing.sm),
                                        StatusBadge.complaint(
                                          item.status,
                                          compact: true,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      item.keterangan,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Dilaporkan ${AppFormatters.dateTime(item.createdAt)}',
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                    if (item.teknisi != null ||
                                        item.jadwalDatang != null ||
                                        item.adminResponse != null) ...[
                                      const SizedBox(height: AppSpacing.md),
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(
                                          AppSpacing.md,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.background,
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.button,
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (item.teknisi != null &&
                                                item.teknisi!.isNotEmpty)
                                              Text(
                                                'Teknisi: ${item.teknisi!}',
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .bodySmall
                                                    ?.copyWith(
                                                      color:
                                                          AppColors.textPrimary,
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                            if (item.jadwalDatang != null &&
                                                item.jadwalDatang!.isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 2,
                                                ),
                                                child: Text(
                                                  'Jadwal kunjungan: ${item.jadwalDatang!}',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall
                                                      ?.copyWith(
                                                        color:
                                                            AppColors.primary,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                      ),
                                                ),
                                              ),
                                            if (item.adminResponse != null &&
                                                item.adminResponse!.isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                  top: 4,
                                                ),
                                                child: Text(
                                                  'Tanggapan: ${item.adminResponse!}',
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .bodySmall,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    if (hasPhoto) ...[
                                      const SizedBox(height: AppSpacing.sm),
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: OutlinedButton.icon(
                                          onPressed: () =>
                                              showLocalImagePreview(
                                            context,
                                            imagePath: item.fotoPath!,
                                            title: 'Foto Lampiran Gangguan',
                                          ),
                                          icon: const Icon(
                                            Icons.image_outlined,
                                            size: 16,
                                          ),
                                          label: const Text('Lihat foto'),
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
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
