import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../models/user_model.dart';
import 'database_service.dart';

class AuthResult {
  final bool success;
  final String? errorMessage;
  final AppUser? user;

  const AuthResult({
    required this.success,
    this.errorMessage,
    this.user,
  });
}

class AuthService extends ChangeNotifier {
  AuthService._();
  static final AuthService instance = AuthService._();

  static const _sessionUserKey = 'active_user_id';
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final Map<String, String> _memoryFallback = {};

  @visibleForTesting
  bool useMemoryStorageOnly = false;

  AppUser? _currentUser;
  AppUser? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;

  Future<String?> _readSession(String key) async {
    if (useMemoryStorageOnly) return _memoryFallback[key];
    try {
      return await _secureStorage.read(key: key);
    } catch (_) {
      return _memoryFallback[key];
    }
  }

  Future<void> _writeSession(String key, String value) async {
    _memoryFallback[key] = value;
    if (useMemoryStorageOnly) return;
    try {
      await _secureStorage.write(key: key, value: value);
    } catch (_) {
      // Fallback already populated for unsupported/test environments.
    }
  }

  Future<void> _deleteSession(String key) async {
    _memoryFallback.remove(key);
    if (useMemoryStorageOnly) return;
    try {
      await _secureStorage.delete(key: key);
    } catch (_) {
      // Ignore in test/unsupported environments.
    }
  }

  Future<void> init() async {
    final userIdRaw = await _readSession(_sessionUserKey);
    if (userIdRaw == null) {
      _currentUser = null;
      return;
    }
    final userId = int.tryParse(userIdRaw);
    if (userId == null) {
      _currentUser = null;
      return;
    }
    _currentUser = await DatabaseService.instance.getUserById(userId);
    notifyListeners();
  }

  String? _validateEmail(String email) {
    final trimmed = email.trim();
    if (trimmed.isEmpty) return 'Please enter your email address.';
    final emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
    if (!emailRegex.hasMatch(trimmed)) {
      return 'Please enter a valid email address.';
    }
    return null;
  }

  Future<AuthResult> signUp({
    required String fullName,
    required String email,
    required String password,
    required bool agreedToTerms,
  }) async {
    if (!agreedToTerms) {
      return const AuthResult(
        success: false,
        errorMessage: 'Please accept the Terms and Privacy Policy.',
      );
    }
    if (fullName.trim().length < 2) {
      return const AuthResult(
        success: false,
        errorMessage: 'Please enter your full name.',
      );
    }
    final emailErr = _validateEmail(email);
    if (emailErr != null) {
      return AuthResult(success: false, errorMessage: emailErr);
    }
    if (password.length < 6) {
      return const AuthResult(
        success: false,
        errorMessage: 'Password must be at least 6 characters long.',
      );
    }

    final user = await DatabaseService.instance.createUser(
      fullName: fullName,
      email: email,
      password: password,
    );
    if (user == null) {
      return const AuthResult(
        success: false,
        errorMessage: 'An account with this email already exists.',
      );
    }

    _currentUser = user;
    await _writeSession(_sessionUserKey, user.id.toString());
    notifyListeners();
    return AuthResult(success: true, user: user);
  }

  Future<AuthResult> login({
    required String email,
    required String password,
    required bool agreedToTerms,
  }) async {
    if (!agreedToTerms) {
      return const AuthResult(
        success: false,
        errorMessage: 'Please accept the Terms and Privacy Policy.',
      );
    }
    final emailErr = _validateEmail(email);
    if (emailErr != null) {
      return AuthResult(success: false, errorMessage: emailErr);
    }
    if (password.isEmpty) {
      return const AuthResult(
        success: false,
        errorMessage: 'Please enter your password.',
      );
    }

    final user = await DatabaseService.instance.authenticateUser(
      email: email,
      password: password,
    );
    if (user == null) {
      return const AuthResult(
        success: false,
        errorMessage: 'Invalid email or password.',
      );
    }

    _currentUser = user;
    await _writeSession(_sessionUserKey, user.id.toString());
    notifyListeners();
    return AuthResult(success: true, user: user);
  }

  Future<void> logout() async {
    _currentUser = null;
    await _deleteSession(_sessionUserKey);
    notifyListeners();
  }
}
