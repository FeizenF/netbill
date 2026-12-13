// Model data immutable untuk aplikasi NetBill.
// Warna dan ikon status ditentukan di layer UI, bukan di dalam model.

DateTime _parseDateTime(dynamic value, {DateTime? fallback}) {
  if (value is String && value.isNotEmpty) {
    final normalized = value.contains('T') ? value : value.replaceFirst(' ', 'T');
    return DateTime.tryParse(normalized) ?? fallback ?? DateTime.now();
  }
  return fallback ?? DateTime.now();
}

DateTime? _parseNullableDateTime(dynamic value) {
  if (value is String && value.isNotEmpty) {
    final normalized = value.contains('T') ? value : value.replaceFirst(' ', 'T');
    return DateTime.tryParse(normalized);
  }
  return null;
}

class User {
  final int id;
  final String username;
  final String passwordHash;
  final String role;
  final DateTime createdAt;

  const User({
    required this.id,
    required this.username,
    required this.passwordHash,
    required this.role,
    required this.createdAt,
  });

  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: (map['id'] as int?) ?? 0,
      username: (map['username'] as String?) ?? '',
      passwordHash: (map['password_hash'] as String?) ?? '',
      role: (map['role'] as String?) ?? 'customer',
      createdAt: _parseDateTime(map['created_at']),
    );
  }

  Map<String, dynamic> toMap({bool includeId = true}) {
    final data = <String, dynamic>{
      'username': username,
      'password_hash': passwordHash,
      'role': role,
      'created_at': createdAt.toIso8601String(),
    };
    if (includeId && id > 0) data['id'] = id;
    return data;
  }

  User copyWith({
    int? id,
    String? username,
    String? passwordHash,
    String? role,
    DateTime? createdAt,
  }) {
    return User(
      id: id ?? this.id,
      username: username ?? this.username,
      passwordHash: passwordHash ?? this.passwordHash,
      role: role ?? this.role,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class Customer {
  final int id;
  final int userId;
  final String nomorPelanggan;
  final String nama;
  final String noHp;
  final String alamatPemasangan;
  final String? nomorRouter;
  final int statusLayanan;
  final int? paketId;
  final DateTime createdAt;

  const Customer({
    required this.id,
    required this.userId,
    required this.nomorPelanggan,
    required this.nama,
    required this.noHp,
    required this.alamatPemasangan,
    this.nomorRouter,
    required this.statusLayanan,
    this.paketId,
    required this.createdAt,
  });

  factory Customer.fromMap(Map<String, dynamic> map) {
    return Customer(
      id: (map['id'] as int?) ?? 0,
      userId: (map['user_id'] as int?) ?? 0,
      nomorPelanggan: (map['nomor_pelanggan'] as String?) ?? '',
      nama: (map['nama'] as String?) ?? '',
      noHp: (map['no_hp'] as String?) ?? '',
      alamatPemasangan: (map['alamat_pemasangan'] as String?) ?? '',
      nomorRouter: map['nomor_router'] as String?,
      statusLayanan: (map['status_layanan'] as int?) ?? 0,
      paketId: map['paket_id'] as int?,
      createdAt: _parseDateTime(map['created_at']),
    );
  }

  Map<String, dynamic> toMap({bool includeId = true}) {
    final data = <String, dynamic>{
      'user_id': userId,
      'nomor_pelanggan': nomorPelanggan,
      'nama': nama,
      'no_hp': noHp,
      'alamat_pemasangan': alamatPemasangan,
      'nomor_router': nomorRouter,
      'status_layanan': statusLayanan,
      'paket_id': paketId,
      'created_at': createdAt.toIso8601String(),
    };
    if (includeId && id > 0) data['id'] = id;
    return data;
  }

  Customer copyWith({
    int? id,
    int? userId,
    String? nomorPelanggan,
    String? nama,
    String? noHp,
    String? alamatPemasangan,
    String? nomorRouter,
    int? statusLayanan,
    int? paketId,
    DateTime? createdAt,
  }) {
    return Customer(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      nomorPelanggan: nomorPelanggan ?? this.nomorPelanggan,
      nama: nama ?? this.nama,
      noHp: noHp ?? this.noHp,
      alamatPemasangan: alamatPemasangan ?? this.alamatPemasangan,
      nomorRouter: nomorRouter ?? this.nomorRouter,
      statusLayanan: statusLayanan ?? this.statusLayanan,
      paketId: paketId ?? this.paketId,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class InternetPackage {
  final int id;
  final String nama;
  final String kecepatan;
  final int harga;
  final int masaBerlakuHari;
  final int biayaPasang;
  final int urutan;
  final bool isActive;

  const InternetPackage({
    required this.id,
    required this.nama,
    required this.kecepatan,
    required this.harga,
    required this.masaBerlakuHari,
    required this.biayaPasang,
    required this.urutan,
    this.isActive = true,
  });

  factory InternetPackage.fromMap(Map<String, dynamic> map) {
    return InternetPackage(
      id: (map['id'] as int?) ?? 0,
      nama: (map['nama'] as String?) ?? '',
      kecepatan: (map['kecepatan'] as String?) ?? '',
      harga: (map['harga'] as int?) ?? 0,
      masaBerlakuHari: (map['masa_berlaku_hari'] as int?) ?? 30,
      biayaPasang: (map['biaya_pasang'] as int?) ?? 0,
      urutan: (map['urutan'] as int?) ?? 0,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
    );
  }

  Map<String, dynamic> toMap({bool includeId = true}) {
    final data = <String, dynamic>{
      'nama': nama,
      'kecepatan': kecepatan,
      'harga': harga,
      'masa_berlaku_hari': masaBerlakuHari,
      'biaya_pasang': biayaPasang,
      'urutan': urutan,
      'is_active': isActive ? 1 : 0,
    };
    if (includeId && id > 0) data['id'] = id;
    return data;
  }

  InternetPackage copyWith({
    int? id,
    String? nama,
    String? kecepatan,
    int? harga,
    int? masaBerlakuHari,
    int? biayaPasang,
    int? urutan,
    bool? isActive,
  }) {
    return InternetPackage(
      id: id ?? this.id,
      nama: nama ?? this.nama,
      kecepatan: kecepatan ?? this.kecepatan,
      harga: harga ?? this.harga,
      masaBerlakuHari: masaBerlakuHari ?? this.masaBerlakuHari,
      biayaPasang: biayaPasang ?? this.biayaPasang,
      urutan: urutan ?? this.urutan,
      isActive: isActive ?? this.isActive,
    );
  }
}

class Invoice {
  final int id;
  final int customerId;
  final int? packageId;
  final String periode;
  final int amount;
  final DateTime dueDate;
  final int status;
  final String? proofPath;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Invoice({
    required this.id,
    required this.customerId,
    this.packageId,
    required this.periode,
    required this.amount,
    required this.dueDate,
    required this.status,
    this.proofPath,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Invoice.fromMap(Map<String, dynamic> map) {
    return Invoice(
      id: (map['id'] as int?) ?? 0,
      customerId: (map['customer_id'] as int?) ?? 0,
      packageId: map['package_id'] as int?,
      periode: (map['periode'] as String?) ?? '',
      amount: (map['amount'] as int?) ?? 0,
      dueDate: _parseDateTime(map['due_date']),
      status: (map['status'] as int?) ?? 0,
      proofPath: map['proof_path'] as String?,
      createdAt: _parseDateTime(map['created_at']),
      updatedAt: _parseDateTime(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap({bool includeId = true}) {
    final data = <String, dynamic>{
      'customer_id': customerId,
      'package_id': packageId,
      'periode': periode,
      'amount': amount,
      'due_date': dueDate.toIso8601String(),
      'status': status,
      'proof_path': proofPath,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
    if (includeId && id > 0) data['id'] = id;
    return data;
  }

  Invoice copyWith({
    int? id,
    int? customerId,
    int? packageId,
    String? periode,
    int? amount,
    DateTime? dueDate,
    int? status,
    String? proofPath,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return Invoice(
      id: id ?? this.id,
      customerId: customerId ?? this.customerId,
      packageId: packageId ?? this.packageId,
      periode: periode ?? this.periode,
      amount: amount ?? this.amount,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      proofPath: proofPath ?? this.proofPath,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class Payment {
  final int id;
  final int invoiceId;
  final int amount;
  final String? proofPath;
  final int status;
  final DateTime? verifiedAt;
  final String? verificationReason;
  final int? verifiedBy;
  final String? paymentMethodName;
  final DateTime createdAt;

  const Payment({
    required this.id,
    required this.invoiceId,
    required this.amount,
    this.proofPath,
    required this.status,
    this.verifiedAt,
    this.verificationReason,
    this.verifiedBy,
    this.paymentMethodName,
    required this.createdAt,
  });

  factory Payment.fromMap(Map<String, dynamic> map) {
    return Payment(
      id: (map['id'] as int?) ?? 0,
      invoiceId: (map['invoice_id'] as int?) ?? 0,
      amount: (map['amount'] as int?) ?? 0,
      proofPath: map['proof_path'] as String?,
      status: (map['status'] as int?) ?? 0,
      verifiedAt: _parseNullableDateTime(map['verified_at']),
      verificationReason: map['verification_reason'] as String?,
      verifiedBy: map['verified_by'] as int?,
      paymentMethodName: map['payment_method_name'] as String?,
      createdAt: _parseDateTime(map['created_at']),
    );
  }

  Map<String, dynamic> toMap({bool includeId = true}) {
    final data = <String, dynamic>{
      'invoice_id': invoiceId,
      'amount': amount,
      'proof_path': proofPath,
      'status': status,
      'verified_at': verifiedAt?.toIso8601String(),
      'verification_reason': verificationReason,
      'verified_by': verifiedBy,
      'payment_method_name': paymentMethodName,
      'created_at': createdAt.toIso8601String(),
    };
    if (includeId && id > 0) data['id'] = id;
    return data;
  }

  Payment copyWith({
    int? id,
    int? invoiceId,
    int? amount,
    String? proofPath,
    int? status,
    DateTime? verifiedAt,
    String? verificationReason,
    int? verifiedBy,
    String? paymentMethodName,
    DateTime? createdAt,
  }) {
    return Payment(
      id: id ?? this.id,
      invoiceId: invoiceId ?? this.invoiceId,
      amount: amount ?? this.amount,
      proofPath: proofPath ?? this.proofPath,
      status: status ?? this.status,
      verifiedAt: verifiedAt ?? this.verifiedAt,
      verificationReason: verificationReason ?? this.verificationReason,
      verifiedBy: verifiedBy ?? this.verifiedBy,
      paymentMethodName: paymentMethodName ?? this.paymentMethodName,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

class Complaint {
  final int id;
  final int customerId;
  final String kategori;
  final String keterangan;
  final String? fotoPath;
  final int status;
  final String? teknisi;
  final String? jadwalDatang;
  final String? adminResponse;
  final DateTime createdAt;
  final DateTime updatedAt;

  const Complaint({
    required this.id,
    required this.customerId,
    required this.kategori,
    required this.keterangan,
    this.fotoPath,
    required this.status,
    this.teknisi,
    this.jadwalDatang,
    this.adminResponse,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Complaint.fromMap(Map<String, dynamic> map) {
    return Complaint(
      id: (map['id'] as int?) ?? 0,
      customerId: (map['customer_id'] as int?) ?? 0,
      kategori: (map['kategori'] as String?) ?? '',
      keterangan: (map['keterangan'] as String?) ?? '',
      fotoPath: map['foto_path'] as String?,
      status: (map['status'] as int?) ?? 0,
      teknisi: map['teknisi'] as String?,
      jadwalDatang: map['jadwal_datang'] as String?,
      adminResponse: map['admin_response'] as String?,
      createdAt: _parseDateTime(map['created_at']),
      updatedAt: _parseDateTime(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap({bool includeId = true}) {
    final data = <String, dynamic>{
      'customer_id': customerId,
      'kategori': kategori,
      'keterangan': keterangan,
      'foto_path': fotoPath,
      'status': status,
      'teknisi': teknisi,
      'jadwal_datang': jadwalDatang,
      'admin_response': adminResponse,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
    if (includeId && id > 0) data['id'] = id;
    return data;
  }
}

/// Dinamai AppNotification agar tidak bentrok dengan class Notification milik Flutter.
class AppNotification {
  final int id;
  final int userId;
  final String type;
  final String title;
  final String message;
  final bool isRead;
  final int? relatedId;
  final DateTime createdAt;

  const AppNotification({
    required this.id,
    required this.userId,
    required this.type,
    required this.title,
    required this.message,
    required this.isRead,
    this.relatedId,
    required this.createdAt,
  });

  factory AppNotification.fromMap(Map<String, dynamic> map) {
    return AppNotification(
      id: (map['id'] as int?) ?? 0,
      userId: (map['user_id'] as int?) ?? 0,
      type: (map['type'] as String?) ?? '',
      title: (map['title'] as String?) ?? '',
      message: (map['message'] as String?) ?? '',
      isRead: ((map['read'] as int?) ?? 0) == 1,
      relatedId: map['related_id'] as int?,
      createdAt: _parseDateTime(map['created_at']),
    );
  }

  Map<String, dynamic> toMap({bool includeId = true}) {
    final data = <String, dynamic>{
      'user_id': userId,
      'type': type,
      'title': title,
      'message': message,
      'read': isRead ? 1 : 0,
      'related_id': relatedId,
      'created_at': createdAt.toIso8601String(),
    };
    if (includeId && id > 0) data['id'] = id;
    return data;
  }
}

class PackageChangeRequest {
  final int id;
  final int customerId;
  final int? fromPackageId;
  final int toPackageId;
  final int status;
  final int adminFee;
  final String? adminReason;
  final DateTime createdAt;
  final DateTime? processedAt;

  const PackageChangeRequest({
    required this.id,
    required this.customerId,
    this.fromPackageId,
    required this.toPackageId,
    required this.status,
    required this.adminFee,
    this.adminReason,
    required this.createdAt,
    this.processedAt,
  });

  factory PackageChangeRequest.fromMap(Map<String, dynamic> map) {
    return PackageChangeRequest(
      id: (map['id'] as int?) ?? 0,
      customerId: (map['customer_id'] as int?) ?? 0,
      fromPackageId: map['from_package_id'] as int?,
      toPackageId: (map['to_package_id'] as int?) ?? 0,
      status: (map['status'] as int?) ?? 0,
      adminFee: (map['admin_fee'] as int?) ?? 0,
      adminReason: map['admin_reason'] as String?,
      createdAt: _parseDateTime(map['created_at']),
      processedAt: _parseNullableDateTime(map['processed_at']),
    );
  }

  Map<String, dynamic> toMap({bool includeId = true}) {
    final data = <String, dynamic>{
      'customer_id': customerId,
      'from_package_id': fromPackageId,
      'to_package_id': toPackageId,
      'status': status,
      'admin_fee': adminFee,
      'admin_reason': adminReason,
      'created_at': createdAt.toIso8601String(),
      'processed_at': processedAt?.toIso8601String(),
    };
    if (includeId && id > 0) data['id'] = id;
    return data;
  }
}

class InstallationRequest {
  final int id;
  final int? customerId;
  final String namaPemohon;
  final String noHp;
  final String alamatPemasangan;
  final int? paketId;
  final int biayaPasang;
  final String? catatan;
  final String? assignedTechnisi;
  final String? jadwalKunjungan;
  final int status;
  final String? completedAt;
  final DateTime createdAt;

  const InstallationRequest({
    required this.id,
    this.customerId,
    required this.namaPemohon,
    required this.noHp,
    required this.alamatPemasangan,
    this.paketId,
    required this.biayaPasang,
    this.catatan,
    this.assignedTechnisi,
    this.jadwalKunjungan,
    required this.status,
    this.completedAt,
    required this.createdAt,
  });

  factory InstallationRequest.fromMap(Map<String, dynamic> map) {
    return InstallationRequest(
      id: (map['id'] as int?) ?? 0,
      customerId: map['customer_id'] as int?,
      namaPemohon: (map['nama_pemohon'] as String?) ?? '',
      noHp: (map['no_hp'] as String?) ?? '',
      alamatPemasangan: (map['alamat_pemasangan'] as String?) ?? '',
      paketId: map['paket_id'] as int?,
      biayaPasang: (map['biaya_pasang'] as int?) ?? 0,
      catatan: map['catatan'] as String?,
      assignedTechnisi: map['assigned_technisi'] as String?,
      jadwalKunjungan: map['jadwal_kunjungan'] as String?,
      status: (map['status'] as int?) ?? 0,
      completedAt: map['completed_at'] as String?,
      createdAt: _parseDateTime(map['created_at']),
    );
  }

  Map<String, dynamic> toMap({bool includeId = true}) {
    final data = <String, dynamic>{
      'customer_id': customerId,
      'nama_pemohon': namaPemohon,
      'no_hp': noHp,
      'alamat_pemasangan': alamatPemasangan,
      'paket_id': paketId,
      'biaya_pasang': biayaPasang,
      'catatan': catatan,
      'assigned_technisi': assignedTechnisi,
      'jadwal_kunjungan': jadwalKunjungan,
      'status': status,
      'completed_at': completedAt,
      'created_at': createdAt.toIso8601String(),
    };
    if (includeId && id > 0) data['id'] = id;
    return data;
  }
}

class PaymentMethod {
  final int id;
  final String nama;
  final String tipe;
  final String? nomorRekening;
  final String? atasNama;
  final String? gambarQris;
  final bool isActive;
  final DateTime createdAt;

  const PaymentMethod({
    required this.id,
    required this.nama,
    required this.tipe,
    this.nomorRekening,
    this.atasNama,
    this.gambarQris,
    this.isActive = true,
    required this.createdAt,
  });

  factory PaymentMethod.fromMap(Map<String, dynamic> map) {
    return PaymentMethod(
      id: (map['id'] as int?) ?? 0,
      nama: (map['nama'] as String?) ?? '',
      tipe: (map['tipe'] as String?) ?? 'bank',
      nomorRekening: map['nomor_rekening'] as String?,
      atasNama: map['atas_nama'] as String?,
      gambarQris: map['gambar_qris'] as String?,
      isActive: ((map['is_active'] as int?) ?? 1) == 1,
      createdAt: _parseDateTime(map['created_at']),
    );
  }

  Map<String, dynamic> toMap({bool includeId = true}) {
    final data = <String, dynamic>{
      'nama': nama,
      'tipe': tipe,
      'nomor_rekening': nomorRekening,
      'atas_nama': atasNama,
      'gambar_qris': gambarQris,
      'is_active': isActive ? 1 : 0,
      'created_at': createdAt.toIso8601String(),
    };
    if (includeId && id > 0) data['id'] = id;
    return data;
  }
}

class AppSettings {
  final int id;
  final String namaIsp;
  final String whatsappNumber;
  final String alasanPenolakanDefault;
  final int tanggalJatuhTempo;
  final DateTime createdAt;
  final DateTime updatedAt;

  const AppSettings({
    required this.id,
    required this.namaIsp,
    required this.whatsappNumber,
    required this.alasanPenolakanDefault,
    required this.tanggalJatuhTempo,
    required this.createdAt,
    required this.updatedAt,
  });

  factory AppSettings.fromMap(Map<String, dynamic> map) {
    return AppSettings(
      id: (map['id'] as int?) ?? 1,
      namaIsp: (map['nama_isp'] as String?) ?? 'NetBill RT/RW Net',
      whatsappNumber: (map['whatsapp_number'] as String?) ?? '081200000000',
      alasanPenolakanDefault: (map['alasan_penolakan_default'] as String?) ??
          'Bukti transfer kurang jelas atau nominal tidak sesuai tagihan.',
      tanggalJatuhTempo: (map['tanggal_cicilan'] as int?) ?? 20,
      createdAt: _parseDateTime(map['created_at']),
      updatedAt: _parseDateTime(map['updated_at']),
    );
  }

  Map<String, dynamic> toMap({bool includeId = true}) {
    final data = <String, dynamic>{
      'nama_isp': namaIsp,
      'whatsapp_number': whatsappNumber,
      'alasan_penolakan_default': alasanPenolakanDefault,
      'tanggal_cicilan': tanggalJatuhTempo,
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
    if (includeId && id > 0) data['id'] = id;
    return data;
  }
}

class ActivityLog {
  final int id;
  final int? userId;
  final String action;
  final String? targetType;
  final int? targetId;
  final String? detail;
  final String? ipAddress;
  final DateTime createdAt;

  const ActivityLog({
    required this.id,
    this.userId,
    required this.action,
    this.targetType,
    this.targetId,
    this.detail,
    this.ipAddress,
    required this.createdAt,
  });

  factory ActivityLog.fromMap(Map<String, dynamic> map) {
    return ActivityLog(
      id: (map['id'] as int?) ?? 0,
      userId: map['user_id'] as int?,
      action: (map['action'] as String?) ?? '',
      targetType: map['target_type'] as String?,
      targetId: map['target_id'] as int?,
      detail: map['detail'] as String?,
      ipAddress: map['ip_address'] as String?,
      createdAt: _parseDateTime(map['created_at']),
    );
  }

  Map<String, dynamic> toMap({bool includeId = true}) {
    final data = <String, dynamic>{
      'user_id': userId,
      'action': action,
      'target_type': targetType,
      'target_id': targetId,
      'detail': detail,
      'ip_address': ipAddress,
      'created_at': createdAt.toIso8601String(),
    };
    if (includeId && id > 0) data['id'] = id;
    return data;
  }
}

/// Model gabungan untuk memudahkan tampilan detail tagihan beserta info pelanggan & paket.
class InvoiceWithDetails {
  final Invoice invoice;
  final Customer customer;
  final InternetPackage? package;
  final Payment? latestPayment;

  const InvoiceWithDetails({
    required this.invoice,
    required this.customer,
    this.package,
    this.latestPayment,
  });
}

class PaymentWithDetails {
  final Payment payment;
  final Invoice invoice;
  final Customer customer;
  final InternetPackage? package;

  const PaymentWithDetails({
    required this.payment,
    required this.invoice,
    required this.customer,
    this.package,
  });
}

class ComplaintWithCustomer {
  final Complaint complaint;
  final Customer customer;

  const ComplaintWithCustomer({
    required this.complaint,
    required this.customer,
  });
}

class PackageChangeWithDetails {
  final PackageChangeRequest request;
  final Customer customer;
  final InternetPackage? fromPackage;
  final InternetPackage? toPackage;

  const PackageChangeWithDetails({
    required this.request,
    required this.customer,
    this.fromPackage,
    this.toPackage,
  });
}

class InstallationRequestWithDetails {
  final InstallationRequest request;
  final InternetPackage? package;
  final Customer? customer;

  const InstallationRequestWithDetails({
    required this.request,
    this.package,
    this.customer,
  });
}
