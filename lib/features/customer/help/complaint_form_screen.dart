import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/services/local_image_storage.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/validators.dart';
import 'package:netbill/data/repositories/complaint_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/shared/widgets/confirm_dialog.dart';
import 'package:netbill/shared/widgets/info_row.dart';

class ComplaintFormScreen extends StatefulWidget {
  const ComplaintFormScreen({super.key});

  @override
  State<ComplaintFormScreen> createState() => _ComplaintFormScreenState();
}

class _ComplaintFormScreenState extends State<ComplaintFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descController = TextEditingController();
  final _picker = ImagePicker();
  final _storage = LocalImageStorage();

  String _selectedCategory = ComplaintCategory.all.first;
  File? _attachedPhoto;
  bool _submitting = false;

  @override
  void dispose() {
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final xfile = await _picker.pickImage(
        source: source,
        imageQuality: 80,
        maxWidth: 1600,
      );
      if (xfile == null || !mounted) return;
      final file = File(xfile.path);
      if (await file.length() > LocalImageStorage.maxFileSizeBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Ukuran gambar maksimal 5 MB.')),
        );
        return;
      }
      setState(() => _attachedPhoto = file);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal memilih foto: $e')),
      );
    }
  }

  Future<void> _submit() async {
    if (_submitting) return;
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final confirmed = await showConfirmDialog(
      context,
      title: 'Kirim laporan gangguan?',
      message:
          'Laporan untuk kategori "$_selectedCategory" akan diteruskan ke admin untuk segera ditindaklanjuti.',
      confirmLabel: 'Kirim laporan',
    );
    if (!confirmed || !mounted) return;

    setState(() => _submitting = true);
    try {
      String? savedPath;
      if (_attachedPhoto != null) {
        savedPath = await _storage.saveImage(
          sourceFile: _attachedPhoto!,
          category: 'complaint_photos',
        );
      }

      if (!mounted) return;
      final auth = context.read<AuthProvider>();
      final repo = context.read<ComplaintRepository>();
      await repo.createComplaint(
        requestingUserId: auth.user!.id,
        customerId: auth.customer!.id,
        kategori: _selectedCategory,
        keterangan: _descController.text,
        fotoPath: savedPath,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Laporan gangguan berhasil dikirim.')),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengirim laporan: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Laporkan Gangguan')),
      body: SingleChildScrollView(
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
                    DropdownButtonFormField<String>(
                      initialValue: _selectedCategory,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Kategori gangguan',
                      ),
                      items: ComplaintCategory.all
                          .map(
                            (cat) => DropdownMenuItem(
                              value: cat,
                              child: Text(cat),
                            ),
                          )
                          .toList(),
                      onChanged: _submitting
                          ? null
                          : (val) {
                              if (val != null) {
                                setState(() => _selectedCategory = val);
                              }
                            },
                    ),
                    const SizedBox(height: AppSpacing.screen),
                    TextFormField(
                      controller: _descController,
                      maxLines: 4,
                      enabled: !_submitting,
                      decoration: const InputDecoration(
                        labelText: 'Keterangan kendala',
                        hintText:
                            'Ceritakan sejak kapan gangguan terjadi atau warna lampu pada router Anda.',
                      ),
                      validator: (v) =>
                          AppValidators.requiredText(v, 'Keterangan kendala'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.screen),
              SurfaceSection(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Foto lampiran (opsional)',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      'Misalnya foto lampu indikator router atau kabel yang rusak.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (_attachedPhoto != null) ...[
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius:
                                BorderRadius.circular(AppRadius.button),
                            child: Image.file(
                              _attachedPhoto!,
                              height: 180,
                              width: double.infinity,
                              fit: BoxFit.cover,
                            ),
                          ),
                          Positioned(
                            top: 8,
                            right: 8,
                            child: IconButton.filled(
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.black54,
                                foregroundColor: Colors.white,
                              ),
                              tooltip: 'Hapus foto',
                              onPressed: _submitting
                                  ? null
                                  : () => setState(() => _attachedPhoto = null),
                              icon: const Icon(Icons.close, size: 18),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _submitting
                                ? null
                                : () => _pickPhoto(ImageSource.gallery),
                            icon: const Icon(
                              Icons.photo_library_outlined,
                              size: 18,
                            ),
                            label: const Text('Dari galeri'),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _submitting
                                ? null
                                : () => _pickPhoto(ImageSource.camera),
                            icon: const Icon(
                              Icons.camera_alt_outlined,
                              size: 18,
                            ),
                            label: const Text('Ambil foto'),
                          ),
                        ),
                      ],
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
                    : const Text('Kirim laporan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
