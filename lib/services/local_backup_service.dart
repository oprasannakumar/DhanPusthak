import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../database/app_database.dart';
import '../models/transaction_model.dart';
import 'secure_storage_service.dart';
import 'storage_service.dart';

class LocalBackupService {
  LocalBackupService._();
  static final LocalBackupService instance = LocalBackupService._();

  static const String _autoBackupDirKey = 'local_auto_backup_dir_v1';
  static const String _autoSyncEnabledKey = 'local_auto_sync_enabled_v1';
  static const String _lastBackupAtKey = 'local_last_backup_at_v1';
  static const String _backupEncryptedKey = 'local_backup_encrypted_v1';
  static const String _backupPassphraseKey = 'local_backup_passphrase_v1';
  static const String backupFileName = 'dhanpusthak_backup.json';

  Timer? _debounceTimer;
  bool _isWriting = false;
  bool _pendingWrite = false;
  String? lastError;

  Future<String?> getAutoBackupDirectory() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_autoBackupDirKey);
    if (saved != null && saved.trim().isNotEmpty) return saved.trim();
    if (Platform.isAndroid) {
      return '/storage/emulated/0/Download/DhanPusthak';
    }
    return null;
  }

  Future<bool> isAutoSyncEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_autoSyncEnabledKey) ?? false;
  }

  Future<DateTime?> getLastBackupTime() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_lastBackupAtKey);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> _recordLastBackupTime() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastBackupAtKey, DateTime.now().toIso8601String());
  }

  Future<void> setAutoSyncEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoSyncEnabledKey, enabled);
    if (enabled) {
      await writeBackupNow(forceManual: true);
    }
  }

  /// Lets the user pick a folder in File Manager for automatic backups
  /// (creating a `DhanPusthak` subfolder inside it if needed),
  /// saves the folder path, enables Auto-Sync, and writes `dhanpusthak_backup.json`.
  Future<String?> enableAutoBackupInFolder() async {
    final dirPath = await FilePicker.getDirectoryPath(
      dialogTitle: 'Select Folder for DhanPusthak Auto-Backup',
    );
    if (dirPath == null || dirPath.trim().isEmpty) return null;

    var targetDir = dirPath.trim();
    if (!targetDir.endsWith('DhanPusthak')) {
      targetDir = '$targetDir${Platform.pathSeparator}DhanPusthak';
    }
    await Directory(targetDir).create(recursive: true);

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_autoBackupDirKey, targetDir);
    await prefs.setBool(_autoSyncEnabledKey, true);
    await writeBackupNow(forceManual: true);
    return targetDir;
  }

  Future<void> disableAutoBackup() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoSyncEnabledKey, false);
  }

  /// Schedules a fast automatic backup write to the configured File Manager folder.
  void triggerAutoBackup() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(writeBackupNow());
    });
  }

  /// Writes `dhanpusthak_backup.json` to the configured File Manager folder.
  /// Pass [forceManual] = true to write even when Auto-Sync is disabled.
  Future<bool> writeBackupNow({bool forceManual = false}) async {
    if (!forceManual && !(await isAutoSyncEnabled())) {
      return false;
    }
    if (_isWriting) {
      _pendingWrite = true;
      return false;
    }
    _isWriting = true;
    try {
      final dirPath = await getAutoBackupDirectory();
      if (dirPath == null || dirPath.isEmpty) return false;

      final payload = await _buildBackupPayload();
      final rawJson = jsonEncode(payload);
      final isEnc = await isEncryptionEnabled();
      final pass = isEnc ? await getSavedPassphrase() : null;
      final jsonString = (isEnc && pass != null && pass.isNotEmpty)
          ? _encryptPayload(rawJson, pass)
          : rawJson;

      try {
        await Directory(dirPath).create(recursive: true);
        final targetFile = File('$dirPath${Platform.pathSeparator}$backupFileName');
        await targetFile.writeAsString(jsonString, flush: true);
        await _recordLastBackupTime();
        lastError = null;
        return true;
      } catch (e) {
        if (Platform.isAndroid) {
          const fallbackDir = '/storage/emulated/0/Download/DhanPusthak';
          await Directory(fallbackDir).create(recursive: true);
          final targetFile = File('$fallbackDir/$backupFileName');
          try {
            if (await targetFile.exists()) {
              await targetFile.delete();
            }
            await targetFile.writeAsString(jsonString, flush: true);
          } catch (_) {
            // If Android Scoped Storage blocks overwriting/deleting an older
            // install's dhanpusthak_backup.json, write to dhanpusthak_backup_v2.json
            final altFile = File('$fallbackDir/dhanpusthak_backup_v2.json');
            await altFile.writeAsString(jsonString, flush: true);
          }
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(_autoBackupDirKey, fallbackDir);
          await _recordLastBackupTime();
          lastError = null;
          return true;
        }
        rethrow;
      }
    } catch (e) {
      lastError = e.toString();
      debugPrint('LocalBackupService auto-write error: $e');
      return false;
    } finally {
      _isWriting = false;
      if (_pendingWrite) {
        _pendingWrite = false;
        unawaited(writeBackupNow());
      }
    }
  }

  Future<Map<String, dynamic>> _buildBackupPayload() async {
    final prefs = await SharedPreferences.getInstance();
    final txs = await StorageService.instance.getTransactions();

    final prefsMap = <String, dynamic>{};
    for (final key in prefs.getKeys()) {
      final val = prefs.get(key);
      if (val is String ||
          val is bool ||
          val is int ||
          val is double ||
          val is List<String>) {
        prefsMap[key] = val;
      }
    }

    return <String, dynamic>{
      'app': 'DhanPusthak',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'transactions': txs.map((t) => t.toJson()).toList(),
      'prefs': prefsMap,
    };
  }

  /// Picks a `.json` backup file from the File Manager and restores all
  /// transactions, balances, vault data, and preferences locally.
  /// Returns the number of restored transactions, or null if cancelled.
  Future<bool> isEncryptionEnabled() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_backupEncryptedKey) ?? false;
  }

  Future<String?> getSavedPassphrase() async {
    return await SecureStorageService.instance.read(_backupPassphraseKey);
  }

  Future<void> setEncryption(bool enabled, {String? passphrase}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_backupEncryptedKey, enabled);
    if (enabled && passphrase != null && passphrase.isNotEmpty) {
      await SecureStorageService.instance.write(_backupPassphraseKey, passphrase);
    } else if (!enabled) {
      await SecureStorageService.instance.delete(_backupPassphraseKey);
    }
  }

  Uint8List _deriveKey(String passphrase, Uint8List salt) {
    // PBKDF2-HMAC-SHA256 (10,000 iterations, 64 bytes)
    final hmac = Hmac(sha256, utf8.encode(passphrase));
    final out = BytesBuilder();
    for (int block = 1; block <= 2; block++) {
      final blockBytes = Uint8List(4)..buffer.asByteData().setUint32(0, block);
      var u = Uint8List.fromList(hmac.convert([...salt, ...blockBytes]).bytes);
      final t = Uint8List.fromList(u);
      for (int i = 1; i < 10000; i++) {
        u = Uint8List.fromList(hmac.convert(u).bytes);
        for (int j = 0; j < t.length; j++) {
          t[j] ^= u[j];
        }
      }
      out.add(t);
    }
    return out.toBytes();
  }

  Uint8List _xorCtrStream(Uint8List data, Uint8List key, Uint8List iv) {
    final out = Uint8List(data.length);
    int offset = 0;
    int counter = 0;
    while (offset < data.length) {
      final ctrBytes = Uint8List(4)..buffer.asByteData().setUint32(0, counter++);
      final keystream = sha256.convert([...key, ...iv, ...ctrBytes]).bytes;
      for (int i = 0; i < keystream.length && offset < data.length; i++, offset++) {
        out[offset] = data[offset] ^ keystream[i];
      }
    }
    return out;
  }

  String _encryptPayload(String plaintext, String passphrase) {
    final rng = Random.secure();
    final salt = Uint8List.fromList(List<int>.generate(16, (_) => rng.nextInt(256)));
    final iv = Uint8List.fromList(List<int>.generate(16, (_) => rng.nextInt(256)));
    final keyMaterial = _deriveKey(passphrase, salt);
    final encKey = keyMaterial.sublist(0, 32);
    final macKey = keyMaterial.sublist(32, 64);

    final ciphertext = _xorCtrStream(Uint8List.fromList(utf8.encode(plaintext)), encKey, iv);
    final mac = Hmac(sha256, macKey).convert([...iv, ...ciphertext]).bytes;

    return jsonEncode({
      'dhanpusthak_encrypted': true,
      'version': 1,
      'salt': base64Encode(salt),
      'iv': base64Encode(iv),
      'hmac': base64Encode(mac),
      'ciphertext': base64Encode(ciphertext),
    });
  }

  String _decryptPayload(Map<String, dynamic> envelope, String passphrase) {
    final salt = base64Decode(envelope['salt'] as String);
    final iv = base64Decode(envelope['iv'] as String);
    final expectedMac = base64Decode(envelope['hmac'] as String);
    final ciphertext = base64Decode(envelope['ciphertext'] as String);

    final keyMaterial = _deriveKey(passphrase, salt);
    final encKey = keyMaterial.sublist(0, 32);
    final macKey = keyMaterial.sublist(32, 64);

    final actualMac = Hmac(sha256, macKey).convert([...iv, ...ciphertext]).bytes;
    if (actualMac.length != expectedMac.length) {
      throw const FormatException('ENCRYPTED_BACKUP_NEEDS_PASSPHRASE');
    }
    int diff = 0;
    for (int i = 0; i < actualMac.length; i++) {
      diff |= actualMac[i] ^ expectedMac[i];
    }
    if (diff != 0) {
      throw const FormatException('ENCRYPTED_BACKUP_NEEDS_PASSPHRASE');
    }

    final plainBytes = _xorCtrStream(ciphertext, encKey, iv);
    return utf8.decode(plainBytes);
  }

  Future<int?> restoreBackupFromFile({String? passphrase}) async {
    final result = await FilePicker.pickFiles(
      dialogTitle: 'Select DhanPusthak Backup File',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );

    if (result.isEmpty) return null;
    final file = result.first;

    if (file.path == null) {
      throw Exception('Unable to read selected backup file.');
    }
    final rawJson = await File(file.path!).readAsString();

    dynamic decoded = jsonDecode(rawJson);
    if (decoded is Map && decoded['dhanpusthak_encrypted'] == true) {
      final pass = passphrase ?? await getSavedPassphrase();
      if (pass == null || pass.isEmpty) {
        throw const FormatException('ENCRYPTED_BACKUP_NEEDS_PASSPHRASE');
      }
      final decrypted = _decryptPayload(Map<String, dynamic>.from(decoded), pass);
      decoded = jsonDecode(decrypted);
    }
    if (decoded is! Map<String, dynamic> || decoded['app'] != 'DhanPusthak') {
      throw Exception('Invalid DhanPusthak backup file.');
    }

    final prefs = await SharedPreferences.getInstance();
    final prefsMap = decoded['prefs'];
    if (prefsMap is Map) {
      for (final entry in prefsMap.entries) {
        final key = entry.key.toString();
        final val = entry.value;
        if (val is String) {
          await prefs.setString(key, val);
        } else if (val is bool) {
          await prefs.setBool(key, val);
        } else if (val is int) {
          await prefs.setInt(key, val);
        } else if (val is double) {
          await prefs.setDouble(key, val);
        } else if (val is List) {
          await prefs.setStringList(key, val.map((e) => e.toString()).toList());
        }
      }
    }

    final txListRaw = decoded['transactions'];
    final restoredTxs = <FinanceTransaction>[];
    if (txListRaw is List) {
      for (final item in txListRaw) {
        if (item is Map) {
          restoredTxs.add(
            FinanceTransaction.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    try {
      await AppDatabase.instance.replaceAllTransactions(restoredTxs);
    } catch (_) {
      final encoded = restoredTxs.map((t) => jsonEncode(t.toJson())).toList();
      await prefs.setStringList('local_transactions_v2', encoded);
    }

    // Refresh all in-memory caches and notify all listeners
    StorageService.instance.invalidateAllCaches();
    await StorageService.instance.getTransactions(forceRefresh: true);
    await StorageService.instance.getAccountBalanceConfig(forceRefresh: true);
    await StorageService.instance.getCachedInvoices(forceRefresh: true);
    StorageService.instance.transactionsNotifier.value++;
    StorageService.instance.emiPlansNotifier.value++;
    StorageService.instance.recurringNotifier.value++;
    StorageService.instance.formDraftsNotifier.value =
        await StorageService.instance.getFormDrafts();

    return restoredTxs.length;
  }
}
