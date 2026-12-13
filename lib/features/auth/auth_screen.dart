import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/services/whatsapp_service.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/data/repositories/settings_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/features/auth/new_installation_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    setState(() => _errorMessage = null);

    final auth = context.read<AuthProvider>();
    final error = await auth.login(
      identifier: _identifierController.text,
      password: _passwordController.text,
    );

    if (!mounted) return;
    if (error != null) {
      setState(() => _errorMessage = error);
    }
  }

  Future<void> _handleForgotPassword() async {
    final settingsRepo = context.read<SettingsRepository>();
    final settings = await settingsRepo.getSettings();
    if (!mounted) return;

    final openWa = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lupa kata sandi'),
        content: Text(
          'Untuk keamanan akun, reset kata sandi dilakukan oleh admin ${settings.namaIsp}. '
          'Hubungi admin melalui WhatsApp (${settings.whatsappNumber}) dengan menyebutkan nama dan nomor pelanggan Anda.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Tutup'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(ctx).pop(true),
            icon: const Icon(Icons.chat_outlined, size: 18),
            label: const Text('Hubungi admin'),
          ),
        ],
      ),
    );

    if (openWa == true && mounted) {
      final launched = await WhatsAppService.openChat(
        phoneNumber: settings.whatsappNumber,
        message:
            'Halo Admin ${settings.namaIsp}, saya lupa kata sandi akun NetBill saya. Mohon bantuannya untuk reset kata sandi.',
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
  }

  void _fillDemo(String identifier, String password) {
    _identifierController.text = identifier;
    _passwordController.text = password;
    setState(() => _errorMessage = null);
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.screen),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: AppSpacing.md),
                  // Identitas aplikasi tenang & jelas
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.wifi_rounded,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'NetBill',
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(letterSpacing: -0.3),
                            ),
                            Text(
                              'Layanan Internet Pelanggan',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.xl),

                  // Blok form masuk
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Masuk ke akun Anda',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            'Gunakan nomor HP atau nomor pelanggan yang terdaftar.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          if (_errorMessage != null) ...[
                            Container(
                              padding: const EdgeInsets.all(AppSpacing.md),
                              decoration: BoxDecoration(
                                color: AppColors.errorBg,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.button),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(
                                    Icons.error_outline_rounded,
                                    color: AppColors.error,
                                    size: 18,
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                  Expanded(
                                    child: Text(
                                      _errorMessage!,
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(
                                            color: AppColors.error,
                                            fontWeight: FontWeight.w500,
                                          ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpacing.screen),
                          ],
                          TextFormField(
                            controller: _identifierController,
                            textInputAction: TextInputAction.next,
                            enabled: !auth.isBusy,
                            decoration: const InputDecoration(
                              labelText: 'Nomor HP atau Nomor Pelanggan',
                              hintText: 'Contoh: 081234567801 atau NB-0001',
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return 'Masukkan nomor HP atau nomor pelanggan';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.screen),
                          TextFormField(
                            controller: _passwordController,
                            obscureText: _obscurePassword,
                            textInputAction: TextInputAction.done,
                            enabled: !auth.isBusy,
                            onFieldSubmitted: (_) => _handleLogin(),
                            decoration: InputDecoration(
                              labelText: 'Kata sandi',
                              suffixIcon: IconButton(
                                tooltip: _obscurePassword
                                    ? 'Tampilkan kata sandi'
                                    : 'Sembunyikan kata sandi',
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                ),
                              ),
                            ),
                            validator: (v) {
                              if (v == null || v.isEmpty) {
                                return 'Masukkan kata sandi';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed:
                                  auth.isBusy ? null : _handleForgotPassword,
                              child: const Text('Lupa kata sandi?'),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          FilledButton(
                            onPressed: auth.isBusy ? null : _handleLogin,
                            child: auth.isBusy
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Masuk'),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: AppSpacing.screen),

                  // Pengajuan pemasangan baru untuk calon pelanggan
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.screen),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Belum berlangganan internet?',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'Lihat pilihan paket dan ajukan pemasangan baru untuk rumah atau usaha Anda.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: AppSpacing.md),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton(
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) =>
                                      const NewInstallationScreen(),
                                ),
                              );
                            },
                            child: const Text('Ajukan pemasangan baru'),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Bantuan akun demo khusus mode debug
                  if (kDebugMode) ...[
                    const SizedBox(height: AppSpacing.screen),
                    ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
                      collapsedShape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.button),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.button),
                        side: const BorderSide(color: AppColors.border),
                      ),
                      title: Text(
                        'Akun demo (Mode Debug)',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ActionChip(
                              label: const Text('Pelanggan 1 (Belum bayar)'),
                              onPressed: () =>
                                  _fillDemo('081234567801', 'pelanggan123'),
                            ),
                            ActionChip(
                              label: const Text('Pelanggan 2 (Lunas)'),
                              onPressed: () =>
                                  _fillDemo('NB-0002', 'pelanggan123'),
                            ),
                            ActionChip(
                              label: const Text('Pelanggan 3 (Terisolir)'),
                              onPressed: () =>
                                  _fillDemo('NB-0003', 'pelanggan123'),
                            ),
                            ActionChip(
                              label: const Text('Admin'),
                              onPressed: () => _fillDemo('admin', 'admin123'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.lg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
