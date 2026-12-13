import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/themes/app_theme.dart';
import 'package:netbill/core/utils/formatters.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/notification_repository.dart';
import 'package:netbill/features/auth/auth_provider.dart';
import 'package:netbill/shared/widgets/state_views.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _loading = true;
  String? _error;
  List<AppNotification> _items = [];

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
      final user = context.read<AuthProvider>().user;
      if (user == null) {
        throw const FormatException('Sesi tidak ditemukan.');
      }
      final repo = context.read<NotificationRepository>();
      final items = await repo.getForUser(user.id);
      if (!mounted) return;
      setState(() {
        _items = items;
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

  Future<void> _markAllRead() async {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    await context.read<NotificationRepository>().markAllAsRead(user.id);
    await _loadData();
  }

  Future<void> _markOneRead(AppNotification item) async {
    if (item.isRead) return;
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    await context.read<NotificationRepository>().markAsRead(
          userId: user.id,
          notificationId: item.id,
        );
    await _loadData();
  }

  IconData _iconForType(String type) {
    switch (type) {
      case NotificationType.invoiceNew:
      case NotificationType.dueReminder:
        return Icons.receipt_long_outlined;
      case NotificationType.paymentApproved:
        return Icons.check_circle_outline_rounded;
      case NotificationType.paymentRejected:
        return Icons.error_outline_rounded;
      case NotificationType.complaintUpdate:
        return Icons.build_outlined;
      case NotificationType.serviceStatus:
        return Icons.wifi_tethering_outlined;
      case NotificationType.announcement:
        return Icons.campaign_outlined;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  Color _colorForType(String type) {
    switch (type) {
      case NotificationType.paymentApproved:
        return AppColors.success;
      case NotificationType.paymentRejected:
        return AppColors.error;
      case NotificationType.dueReminder:
      case NotificationType.complaintUpdate:
        return AppColors.pending;
      default:
        return AppColors.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _items.any((e) => !e.isRead);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        actions: [
          if (hasUnread)
            TextButton(
              onPressed: _markAllRead,
              child: const Text('Tandai dibaca'),
            ),
        ],
      ),
      body: _loading
          ? const LoadingView()
          : _error != null
              ? ErrorStateView(message: _error!, onRetry: _loadData)
              : _items.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.notifications_off_outlined,
                      title: 'Belum ada notifikasi',
                      subtitle:
                          'Info tagihan, verifikasi pembayaran, pengaduan, dan pengumuman akan muncul di sini.',
                    )
                  : RefreshIndicator(
                      onRefresh: _loadData,
                      child: ListView.separated(
                        physics: const AlwaysScrollableScrollPhysics(),
                        itemCount: _items.length,
                        separatorBuilder: (_, _) => const Divider(),
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          final accent = _colorForType(item.type);
                          return Material(
                            color: item.isRead
                                ? AppColors.surface
                                : AppColors.primaryTint.withValues(alpha: 0.45),
                            child: InkWell(
                              onTap: () => _markOneRead(item),
                              child: Padding(
                                padding: const EdgeInsets.all(AppSpacing.screen),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      _iconForType(item.type),
                                      color: accent,
                                      size: 22,
                                    ),
                                    const SizedBox(width: AppSpacing.md),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item.title,
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .titleSmall
                                                      ?.copyWith(
                                                        fontWeight: item.isRead
                                                            ? FontWeight.w500
                                                            : FontWeight.w700,
                                                      ),
                                                ),
                                              ),
                                              if (!item.isRead)
                                                Container(
                                                  width: 8,
                                                  height: 8,
                                                  margin: const EdgeInsets.only(
                                                    left: 8,
                                                  ),
                                                  decoration:
                                                      const BoxDecoration(
                                                    color: AppColors.primary,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            item.message,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium
                                                ?.copyWith(
                                                  color:
                                                      AppColors.textSecondary,
                                                ),
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            AppFormatters.dateTime(
                                              item.createdAt,
                                            ),
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}
