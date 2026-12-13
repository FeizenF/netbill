import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/services/local_notification_service.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/data/datasource/debug_seeder.dart';
import 'package:netbill/data/datasource/netbill_database.dart';
import 'package:netbill/data/repositories/auth_repository.dart';
import 'package:netbill/data/repositories/billing_repository.dart';
import 'package:netbill/data/repositories/complaint_repository.dart';
import 'package:netbill/data/repositories/customer_repository.dart';
import 'package:netbill/data/repositories/notification_repository.dart';
import 'package:netbill/data/repositories/package_repository.dart';
import 'package:netbill/data/repositories/settings_repository.dart';
import 'package:netbill/features/admin/admin_shell.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/features/auth/auth_screen.dart';
import 'package:netbill/features/customer/customer_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID');
  await LocalNotificationService.instance.initialize();

  final database = NetBillDatabase.instance;
  await DebugSeeder.seedIfNeeded(database);

  runApp(NetBillApp(database: database));
}

class NetBillApp extends StatefulWidget {
  const NetBillApp({super.key, required this.database});

  final NetBillDatabase database;

  @override
  State<NetBillApp> createState() => _NetBillAppState();
}

class _NetBillAppState extends State<NetBillApp> {
  late final AuthRepository _authRepository;
  late final CustomerRepository _customerRepository;
  late final PackageRepository _packageRepository;
  late final BillingRepository _billingRepository;
  late final ComplaintRepository _complaintRepository;
  late final NotificationRepository _notificationRepository;
  late final SettingsRepository _settingsRepository;
  late final AuthProvider _authProvider;

  @override
  void initState() {
    super.initState();
    _authRepository = AuthRepository(widget.database);
    _customerRepository = CustomerRepository(widget.database);
    _packageRepository = PackageRepository(widget.database);
    _billingRepository = BillingRepository(widget.database);
    _complaintRepository = ComplaintRepository(widget.database);
    _notificationRepository = NotificationRepository(widget.database);
    _settingsRepository = SettingsRepository(widget.database);
    _authProvider = AuthProvider(
      authRepository: _authRepository,
      customerRepository: _customerRepository,
    )..restoreSession();
  }

  @override
  void dispose() {
    _authProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<AuthRepository>.value(value: _authRepository),
        Provider<CustomerRepository>.value(value: _customerRepository),
        Provider<PackageRepository>.value(value: _packageRepository),
        Provider<BillingRepository>.value(value: _billingRepository),
        Provider<ComplaintRepository>.value(value: _complaintRepository),
        Provider<NotificationRepository>.value(value: _notificationRepository),
        Provider<SettingsRepository>.value(value: _settingsRepository),
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
      ],
      child: MaterialApp(
        title: 'NetBill',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        locale: const Locale('id', 'ID'),
        supportedLocales: const [Locale('id', 'ID')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const _AppGate(),
      ),
    );
  }
}

/// Layar gerbang awal (splash sederhana) yang memulihkan sesi dan mengarahkan sesuai role.
class _AppGate extends StatelessWidget {
  const _AppGate();

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (!auth.isInitialized) {
      return Scaffold(
        backgroundColor: AppColors.surface,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.wifi_rounded,
                  color: Colors.white,
                  size: 36,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'NetBill',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: AppSpacing.lg),
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
            ],
          ),
        ),
      );
    }

    if (!auth.isLoggedIn) {
      return const AuthScreen();
    }

    if (auth.isAdmin) {
      return const AdminShell();
    }

    return const CustomerShell();
  }
}
