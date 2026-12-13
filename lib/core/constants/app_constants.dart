// Konstanta domain dan status untuk aplikasi NetBill.
// Semua kode status disimpan sebagai integer di SQLite agar konsisten dengan skema awal.

class UserRole {
  UserRole._();

  static const String customer = 'customer';
  static const String admin = 'admin';
}

class ServiceStatus {
  ServiceStatus._();

  static const int active = 0;
  static const int isolated = 1;
  static const int discontinued = 2;

  static String label(int status) {
    switch (status) {
      case active:
        return 'Aktif';
      case isolated:
        return 'Terisolir';
      case discontinued:
        return 'Berhenti';
      default:
        return 'Tidak diketahui';
    }
  }

  static String description(int status) {
    switch (status) {
      case active:
        return 'Koneksi internet Anda berjalan normal dan siap digunakan.';
      case isolated:
        return 'Koneksi sementara dibatasi karena tagihan melewati batas waktu. Selesaikan pembayaran untuk mengaktifkan kembali.';
      case discontinued:
        return 'Layanan internet Anda sedang tidak aktif. Hubungi admin jika ingin berlangganan kembali.';
      default:
        return 'Status layanan sedang diperbarui.';
    }
  }
}

class InvoiceStatus {
  InvoiceStatus._();

  static const int unpaid = 0;
  static const int pendingVerification = 1;
  static const int paid = 2;
  static const int rejected = 3;

  static String label(int status) {
    switch (status) {
      case unpaid:
        return 'Belum dibayar';
      case pendingVerification:
        return 'Menunggu verifikasi';
      case paid:
        return 'Lunas';
      case rejected:
        return 'Ditolak';
      default:
        return 'Tidak diketahui';
    }
  }
}

class PaymentStatus {
  PaymentStatus._();

  static const int pending = 0;
  static const int approved = 1;
  static const int rejected = 2;

  static String label(int status) {
    switch (status) {
      case pending:
        return 'Menunggu verifikasi';
      case approved:
        return 'Disetujui';
      case rejected:
        return 'Ditolak';
      default:
        return 'Tidak diketahui';
    }
  }
}

class ComplaintStatus {
  ComplaintStatus._();

  static const int received = 0;
  static const int inProgress = 1;
  static const int resolved = 2;

  static String label(int status) {
    switch (status) {
      case received:
        return 'Diterima';
      case inProgress:
        return 'Diproses';
      case resolved:
        return 'Selesai';
      default:
        return 'Tidak diketahui';
    }
  }
}

class RequestStatus {
  RequestStatus._();

  static const int pending = 0;
  static const int approved = 1;
  static const int rejected = 2;
  static const int completed = 3;

  static String label(int status) {
    switch (status) {
      case pending:
        return 'Menunggu konfirmasi';
      case approved:
        return 'Disetujui';
      case rejected:
        return 'Ditolak';
      case completed:
        return 'Selesai';
      default:
        return 'Tidak diketahui';
    }
  }
}

class NotificationType {
  NotificationType._();

  static const String invoiceNew = 'invoice_new';
  static const String dueReminder = 'due_reminder';
  static const String paymentApproved = 'payment_approved';
  static const String paymentRejected = 'payment_rejected';
  static const String complaintUpdate = 'complaint_update';
  static const String serviceStatus = 'service_status';
  static const String announcement = 'announcement';
  static const String packageRequest = 'package_request';
  static const String installationRequest = 'installation_request';
}

class ComplaintCategory {
  ComplaintCategory._();

  static const List<String> all = [
    'Internet mati total',
    'Koneksi lambat / putus-putus',
    'Lampu router merah (LOS)',
    'Kabel putus / rusak',
    'Ganti sandi WiFi',
    'Lainnya',
  ];
}

class PaymentMethodType {
  PaymentMethodType._();

  static const String bank = 'bank';
  static const String qris = 'qris';
}
