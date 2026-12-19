import 'package:flutter/widgets.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Hardware-backed Keystore / Keychain storage with safe fallback for unit tests.
class SecureStorageService {
  SecureStorageService._();
  static final SecureStorageService instance = SecureStorageService._();

  static const FlutterSecureStorage _storage = FlutterSecureStorage();

  bool get _isTestEnvironment =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  Future<String?> read(String key) async {
    if (_isTestEnvironment) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('sec_test_$key');
    }
    try {
      return await _storage.read(key: key);
    } catch (e) {
      debugPrint('SecureStorage read error ($key): $e');
      return null;
    }
  }

  Future<void> write(String key, String value) async {
    if (_isTestEnvironment) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('sec_test_$key', value);
      return;
    }
    try {
      await _storage.write(key: key, value: value);
    } catch (e) {
      debugPrint('SecureStorage write error ($key): $e');
    }
  }

  Future<void> delete(String key) async {
    if (_isTestEnvironment) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('sec_test_$key');
      return;
    }
    try {
      await _storage.delete(key: key);
    } catch (e) {
      debugPrint('SecureStorage delete error ($key): $e');
    }
  }
}
