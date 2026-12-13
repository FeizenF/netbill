import 'package:flutter/material.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/features/customer/account/account_screen.dart';
import 'package:netbill/features/customer/bills/bills_screen.dart';
import 'package:netbill/features/customer/help/help_screen.dart';
import 'package:netbill/features/customer/home/customer_home_screen.dart';

/// Navigasi utama pelanggan dengan 4 tab: Beranda, Tagihan, Bantuan, Akun.
/// Menangani tombol kembali Android secara wajar (kembali ke Beranda sebelum keluar).
class CustomerShell extends StatefulWidget {
  const CustomerShell({super.key});

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  int _selectedIndex = 0;

  void _selectTab(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      CustomerHomeScreen(
        key: const ValueKey('tab_home'),
        onSwitchToBills: () => _selectTab(1),
      ),
      const BillsScreen(key: ValueKey('tab_bills')),
      const HelpScreen(key: ValueKey('tab_help')),
      const AccountScreen(key: ValueKey('tab_account')),
    ];

    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      },
      child: Scaffold(
        body: pages[_selectedIndex],
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(
            border: Border(
              top: BorderSide(color: AppColors.divider, width: 1),
            ),
          ),
          child: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: _selectTab,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Beranda',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded),
                label: 'Tagihan',
              ),
              NavigationDestination(
                icon: Icon(Icons.support_agent_outlined),
                selectedIcon: Icon(Icons.support_agent_rounded),
                label: 'Bantuan',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Akun',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
