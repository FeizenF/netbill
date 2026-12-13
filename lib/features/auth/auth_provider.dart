import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:netbill/core/constants/app_constants.dart';
import 'package:netbill/data/models.dart';
import 'package:netbill/data/repositories/auth_repository.dart';
import 'package:netbill/data/repositories/customer_repository.dart';

/// State management autentikasi tunggal berbasis ChangeNotifier.
/// Menyimpan sesi secara persisten di SharedPreferences (lokal).
class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required this.authRepository,
    required this.customerRepository,
  });

  static const String _sessionUserIdKey = 'netbill_session_user_id';

  final AuthRepository authRepository;
  final CustomerRepository customerRepository;

  User? _user;
  Customer? _customer;
  bool _initialized = false;
  bool _isBusy = false;

  User? get user => _user;
  Customer? get customer => _customer;
  bool get isInitialized => _initialized;
  bool get isBusy => _isBusy;
  bool get isLoggedIn => _user != null;
  bool get isAdmin => _user?.role == UserRole.admin;
  bool get isCustomer => _user?.role == UserRole.customer;

  /// Memulihkan sesi yang tersimpan ketika aplikasi dibuka kembali.
  Future<void> restoreSession() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedUserId = prefs.getInt(_sessionUserIdKey);
      if (savedUserId != null) {
        final result = await authRepository.getSessionUser(savedUserId);
        if (result != null) {
          _user = result.user;
          _customer = result.customer;
        } else {
          await prefs.remove(_sessionUserIdKey);
        }
      }
    } catch (e) {
      debugPrint('Gagal memulihkan sesi: $e');
    } finally {
      _initialized = true;
      notifyListeners();
    }
  }

  /// Login menggunakan nomor HP, nomor pelanggan, atau username admin + kata sandi.
  Future<String?> login({
    required String identifier,
    required String password,
  }) async {
    if (_isBusy) return null;
    _isBusy = true;
    notifyListeners();

    try {
      final result = await authRepository.login(
        identifier: identifier,
        password: password,
      );
      if (result == null) {
        return 'Nomor HP/pelanggan atau kata sandi tidak sesuai.';
      }

      _user = result.user;
      _customer = result.customer;

      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(_sessionUserIdKey, result.user.id);
      return null;
    } catch (e) {
      return 'Gagal masuk: $e';
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  /// Memperbarui data pelanggan dari database (mis. setelah status layanan/paket berubah).
  /// Hanya memanggil notifyListeners() jika ada perubahan nyata agar tidak memicu rebuild tak perlu.
  Future<void> refreshProfile() async {
    if (_user == null) return;
    final result = await authRepository.getSessionUser(_user!.id);
    if (result == null) return;

    final userChanged = _user?.username != result.user.username ||
        _user?.role != result.user.role;
    final cOld = _customer;
    final cNew = result.customer;
    final custChanged = cOld?.id != cNew?.id ||
        cOld?.nama != cNew?.nama ||
        cOld?.noHp != cNew?.noHp ||
        cOld?.alamatPemasangan != cNew?.alamatPemasangan ||
        cOld?.nomorRouter != cNew?.nomorRouter ||
        cOld?.statusLayanan != cNew?.statusLayanan ||
        cOld?.paketId != cNew?.paketId;

    _user = result.user;
    _customer = result.customer;
    if (userChanged || custChanged) {
      notifyListeners();
    }
  }

  Future<void> updatePhone(String newPhone) async {
    if (_user == null) return;
    final updated = await customerRepository.updateOwnPhone(
      requestingUserId: _user!.id,
      newPhone: newPhone,
    );
    _customer = updated;
    _user = _user!.copyWith(username: updated.noHp);
    notifyListeners();
  }

  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_user == null) return;
    await authRepository.changePassword(
      userId: _user!.id,
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionUserIdKey);
    _user = null;
    _customer = null;
    notifyListeners();
  }
}
