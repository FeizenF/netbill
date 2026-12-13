import 'package:flutter/material.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/core/themes/app_theme.dart';

/// Indikator status yang selalu menampilkan ikon dan teks terbaca (tidak pernah warna saja).
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.icon,
    required this.foregroundColor,
    required this.backgroundColor,
    this.compact = false,
  });

  final String label;
  final IconData icon;
  final Color foregroundColor;
  final Color backgroundColor;
  final bool compact;

  factory StatusBadge.service(int status, {bool compact = false}) {
    switch (status) {
      case ServiceStatus.active:
        return StatusBadge(
          label: ServiceStatus.label(status),
          icon: Icons.wifi_rounded,
          foregroundColor: AppColors.success,
          backgroundColor: AppColors.successBg,
          compact: compact,
        );
      case ServiceStatus.isolated:
        return StatusBadge(
          label: ServiceStatus.label(status),
          icon: Icons.wifi_off_rounded,
          foregroundColor: AppColors.error,
          backgroundColor: AppColors.errorBg,
          compact: compact,
        );
      default:
        return StatusBadge(
          label: ServiceStatus.label(status),
          icon: Icons.block_rounded,
          foregroundColor: AppColors.textSecondary,
          backgroundColor: AppColors.divider,
          compact: compact,
        );
    }
  }

  factory StatusBadge.invoice(int status, {bool compact = false}) {
    switch (status) {
      case InvoiceStatus.paid:
        return StatusBadge(
          label: InvoiceStatus.label(status),
          icon: Icons.check_circle_outline_rounded,
          foregroundColor: AppColors.success,
          backgroundColor: AppColors.successBg,
          compact: compact,
        );
      case InvoiceStatus.pendingVerification:
        return StatusBadge(
          label: InvoiceStatus.label(status),
          icon: Icons.schedule_rounded,
          foregroundColor: AppColors.pending,
          backgroundColor: AppColors.pendingBg,
          compact: compact,
        );
      case InvoiceStatus.rejected:
        return StatusBadge(
          label: InvoiceStatus.label(status),
          icon: Icons.error_outline_rounded,
          foregroundColor: AppColors.error,
          backgroundColor: AppColors.errorBg,
          compact: compact,
        );
      default:
        return StatusBadge(
          label: InvoiceStatus.label(status),
          icon: Icons.receipt_long_outlined,
          foregroundColor: AppColors.pending,
          backgroundColor: AppColors.pendingBg,
          compact: compact,
        );
    }
  }

  factory StatusBadge.payment(int status, {bool compact = false}) {
    switch (status) {
      case PaymentStatus.approved:
        return StatusBadge(
          label: PaymentStatus.label(status),
          icon: Icons.check_circle_outline_rounded,
          foregroundColor: AppColors.success,
          backgroundColor: AppColors.successBg,
          compact: compact,
        );
      case PaymentStatus.rejected:
        return StatusBadge(
          label: PaymentStatus.label(status),
          icon: Icons.cancel_outlined,
          foregroundColor: AppColors.error,
          backgroundColor: AppColors.errorBg,
          compact: compact,
        );
      default:
        return StatusBadge(
          label: PaymentStatus.label(status),
          icon: Icons.schedule_rounded,
          foregroundColor: AppColors.pending,
          backgroundColor: AppColors.pendingBg,
          compact: compact,
        );
    }
  }

  factory StatusBadge.complaint(int status, {bool compact = false}) {
    switch (status) {
      case ComplaintStatus.resolved:
        return StatusBadge(
          label: ComplaintStatus.label(status),
          icon: Icons.check_circle_outline_rounded,
          foregroundColor: AppColors.success,
          backgroundColor: AppColors.successBg,
          compact: compact,
        );
      case ComplaintStatus.inProgress:
        return StatusBadge(
          label: ComplaintStatus.label(status),
          icon: Icons.build_outlined,
          foregroundColor: AppColors.pending,
          backgroundColor: AppColors.pendingBg,
          compact: compact,
        );
      default:
        return StatusBadge(
          label: ComplaintStatus.label(status),
          icon: Icons.inbox_outlined,
          foregroundColor: AppColors.primary,
          backgroundColor: AppColors.primaryTint,
          compact: compact,
        );
    }
  }

  factory StatusBadge.request(int status, {bool compact = false}) {
    switch (status) {
      case RequestStatus.approved:
      case RequestStatus.completed:
        return StatusBadge(
          label: RequestStatus.label(status),
          icon: Icons.check_circle_outline_rounded,
          foregroundColor: AppColors.success,
          backgroundColor: AppColors.successBg,
          compact: compact,
        );
      case RequestStatus.rejected:
        return StatusBadge(
          label: RequestStatus.label(status),
          icon: Icons.cancel_outlined,
          foregroundColor: AppColors.error,
          backgroundColor: AppColors.errorBg,
          compact: compact,
        );
      default:
        return StatusBadge(
          label: RequestStatus.label(status),
          icon: Icons.schedule_rounded,
          foregroundColor: AppColors.pending,
          backgroundColor: AppColors.pendingBg,
          compact: compact,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 4 : 5,
      ),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: compact ? 14 : 16,
            color: foregroundColor,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppTheme.fontFamily,
                fontSize: compact ? 12 : 13,
                fontWeight: FontWeight.w600,
                color: foregroundColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
