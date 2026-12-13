import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/features/admin/admin_billing_screen.dart';
import 'package:netbill/features/admin/admin_complaints_screen.dart';
import 'package:netbill/features/admin/admin_customers_screen.dart';
import 'package:netbill/features/admin/admin_packages_screen.dart';
import 'package:netbill/features/admin/admin_payments_screen.dart';
import 'package:netbill/features/admin/admin_service_requests_screen.dart';
import 'package:netbill/features/admin/admin_settings_screen.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/shared/widgets/confirm_dialog.dart';

/// Menu utama admin yang sederhana dan fungsional memakai komponen Material standar.
class AdminShell extends StatelessWidget {
  const AdminShell({super.key});

  Future<void> _logout(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Keluar dari akun admin?',
      message: 'Anda akan keluar dari mode pengelolaan admin.',
      confirmLabel: 'Keluar',
      isDestructive: true,
    );
    if (confirmed && context.mounted) {
      await Future<void>.delayed(const Duration(milliseconds: 180));
      if (!context.mounted) return;
      await context.read<AuthProvider>().logout();
    }
  }

  @override
  Widget build(BuildContext context) {
    final menuItems = <(IconData, String, String, Widget Function())>[
      (
        Icons.people_outline,
        'Kelola Pelanggan',
        'Tambah, ubah data, kredensial, dan status layanan (Aktif/Terisolir/Berhenti)',
        () => const AdminCustomersScreen(),
      ),
      (
        Icons.wifi_outlined,
        'Kelola Paket Internet',
        'Tambah, ubah tarif, kecepatan, dan aktif/nonaktifkan paket',
        () => const AdminPackagesScreen(),
      ),
      (
        Icons.receipt_long_outlined,
        'Kelola Tagihan Bulanan',
        'Buat tagihan bulanan massal tanpa duplikat dan lihat daftar tagihan',
        () => const AdminBillingScreen(),
      ),
      (
        Icons.fact_check_outlined,
        'Verifikasi Pembayaran',
        'Periksa bukti transfer, setujui atau tolak pembayaran, riwayat bayar',
        () => const AdminPaymentsScreen(),
      ),
      (
        Icons.swap_horiz_outlined,
        'Permintaan Layanan',
        'Persetujuan perubahan paket dan jadwal pemasangan baru',
        () => const AdminServiceRequestsScreen(),
      ),
      (
        Icons.support_agent_outlined,
        'Kelola Pengaduan',
        'Perbarui status gangguan, tugaskan teknisi, dan jadwal kunjungan',
        () => const AdminComplaintsScreen(),
      ),
      (
        Icons.settings_outlined,
        'Pengaturan & Pengumuman',
        'Rekening bank, QRIS lokal, nomor WhatsApp, jatuh tempo, pengumuman',
        () => const AdminSettingsScreen(),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admin NetBill'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            onPressed: () => _logout(context),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: ListView.separated(
        itemCount: menuItems.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (context, index) {
          final (icon, title, subtitle, builder) = menuItems[index];
          return ListTile(
            leading: Icon(icon),
            title: Text(title),
            subtitle: Text(subtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => builder()),
              );
            },
          );
        },
      ),
    );
  }
}
