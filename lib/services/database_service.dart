import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../models/media_item.dart';
import '../models/user_model.dart';

class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  Database? _db;

  Future<Database> get database async {
    if (_db != null) return _db!;
    _db = await _initDb();
    return _db!;
  }

  /// Allows injecting an in-memory or custom database during tests.
  @visibleForTesting
  void setTestDatabase(Database db) {
    _db = db;
  }

  Future<Database> _initDb() async {
    String dbPath;
    if (kIsWeb) {
      dbPath = 'secure_photo_gallery.db';
    } else {
      final dir = await getApplicationDocumentsDirectory();
      dbPath = p.join(dir.path, 'secure_photo_gallery.db');
    }

    return openDatabase(
      dbPath,
      version: 1,
      onCreate: createTables,
    );
  }

  Future<void> createTables(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        salt TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS vault_config (
        user_id INTEGER PRIMARY KEY,
        lock_type TEXT NOT NULL,
        secret_hash TEXT NOT NULL,
        salt TEXT NOT NULL,
        biometrics_enabled INTEGER NOT NULL DEFAULT 1,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS vault_items (
        id TEXT PRIMARY KEY,
        user_id INTEGER NOT NULL,
        title TEXT NOT NULL,
        file_path TEXT NOT NULL,
        media_type TEXT NOT NULL,
        duration TEXT,
        date_time TEXT NOT NULL,
        location TEXT NOT NULL,
        size TEXT NOT NULL,
        resolution TEXT NOT NULL,
        is_favorite INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS favorites (
        user_id INTEGER NOT NULL,
        media_id TEXT NOT NULL,
        PRIMARY KEY (user_id, media_id)
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_settings (
        user_id INTEGER PRIMARY KEY,
        backup_enabled INTEGER NOT NULL DEFAULT 0,
        auto_sync INTEGER NOT NULL DEFAULT 1,
        original_quality INTEGER NOT NULL DEFAULT 1
      )
    ''');
  }

  // --- Crypto Helpers ---

  String generateSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes);
  }

  String hashSecret(String secret, String salt) {
    final bytes = utf8.encode('$salt:$secret');
    return sha256.convert(bytes).toString();
  }

  // --- Users ---

  Future<AppUser?> createUser({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final db = await database;
    final normalizedEmail = email.trim().toLowerCase();
    final existing = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      return null;
    }

    final salt = generateSalt();
    final hash = hashSecret(password, salt);
    final now = DateTime.now().toIso8601String();

    final id = await db.insert('users', {
      'full_name': fullName.trim(),
      'email': normalizedEmail,
      'password_hash': hash,
      'salt': salt,
      'created_at': now,
    });

    await db.insert('user_settings', {
      'user_id': id,
      'backup_enabled': 0,
      'auto_sync': 1,
      'original_quality': 1,
    });

    return AppUser(
      id: id,
      fullName: fullName.trim(),
      email: normalizedEmail,
      createdAt: DateTime.parse(now),
    );
  }

  Future<AppUser?> authenticateUser({
    required String email,
    required String password,
  }) async {
    final db = await database;
    final normalizedEmail = email.trim().toLowerCase();
    final rows = await db.query(
      'users',
      where: 'email = ?',
      whereArgs: [normalizedEmail],
      limit: 1,
    );
    if (rows.isEmpty) return null;

    final row = rows.first;
    final salt = row['salt'] as String;
    final storedHash = row['password_hash'] as String;
    final inputHash = hashSecret(password, salt);

    if (inputHash != storedHash) return null;
    return AppUser.fromMap(row);
  }

  Future<AppUser?> getUserById(int id) async {
    final db = await database;
    final rows = await db.query(
      'users',
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return AppUser.fromMap(rows.first);
  }

  // --- Vault Configuration ---

  Future<VaultConfig> getVaultConfig(int userId) async {
    final db = await database;
    final rows = await db.query(
      'vault_config',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return VaultConfig(
        userId: userId,
        lockType: VaultLockType.none,
        biometricsEnabled: false,
      );
    }
    final row = rows.first;
    return VaultConfig(
      userId: userId,
      lockType: VaultLockType.fromString(row['lock_type'] as String?),
      biometricsEnabled: (row['biometrics_enabled'] as int? ?? 0) == 1,
    );
  }

  Future<void> saveVaultConfig({
    required int userId,
    required VaultLockType lockType,
    required String secret,
    required bool biometricsEnabled,
  }) async {
    final db = await database;
    final salt = generateSalt();
    final hash = hashSecret(secret, salt);

    await db.insert(
      'vault_config',
      {
        'user_id': userId,
        'lock_type': lockType.storageKey,
        'secret_hash': hash,
        'salt': salt,
        'biometrics_enabled': biometricsEnabled ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> setBiometricsEnabled(int userId, bool enabled) async {
    final db = await database;
    await db.update(
      'vault_config',
      {'biometrics_enabled': enabled ? 1 : 0},
      where: 'user_id = ?',
      whereArgs: [userId],
    );
  }

  Future<bool> verifyVaultSecret(int userId, String secret) async {
    final db = await database;
    final rows = await db.query(
      'vault_config',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) return false;
    final row = rows.first;
    final salt = row['salt'] as String;
    final expectedHash = row['secret_hash'] as String;
    return hashSecret(secret, salt) == expectedHash;
  }

  // --- Vault Media Items ---

  Future<void> insertVaultItem({
    required int userId,
    required MediaItem item,
  }) async {
    final db = await database;
    await db.insert(
      'vault_items',
      {
        'id': item.id,
        'user_id': userId,
        'title': item.title,
        'file_path': item.localFilePath ?? '',
        'media_type': item.isVideo ? 'video' : 'photo',
        'duration': item.duration,
        'date_time': item.dateTime.toIso8601String(),
        'location': item.location,
        'size': item.size,
        'resolution': item.resolution,
        'is_favorite': item.isFavorite ? 1 : 0,
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<MediaItem>> getVaultItems(int userId) async {
    final db = await database;
    final rows = await db.query(
      'vault_items',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'date_time DESC',
    );
    return rows.map((row) {
      final path = row['file_path'] as String;
      return MediaItem(
        id: row['id'] as String,
        title: row['title'] as String,
        localFilePath: path,
        isVaultItem: true,
        isLocked: true,
        type: (row['media_type'] as String) == 'video' ? MediaType.video : MediaType.photo,
        duration: row['duration'] as String?,
        dateTime: DateTime.tryParse(row['date_time'] as String) ?? DateTime.now(),
        location: row['location'] as String? ?? 'Locked Folder',
        size: row['size'] as String? ?? '—',
        resolution: row['resolution'] as String? ?? '—',
        isFavorite: (row['is_favorite'] as int? ?? 0) == 1,
      );
    }).where((item) {
      if (item.localFilePath == null || item.localFilePath!.isEmpty) return false;
      return File(item.localFilePath!).existsSync();
    }).toList();
  }

  Future<void> deleteVaultItem(String itemId) async {
    final db = await database;
    await db.delete('vault_items', where: 'id = ?', whereArgs: [itemId]);
  }

  Future<void> updateVaultItemFavorite(String itemId, bool isFavorite) async {
    final db = await database;
    await db.update(
      'vault_items',
      {'is_favorite': isFavorite ? 1 : 0},
      where: 'id = ?',
      whereArgs: [itemId],
    );
  }

  // --- Favorites ---

  Future<Set<String>> getFavoriteIds(int userId) async {
    final db = await database;
    final rows = await db.query(
      'favorites',
      columns: ['media_id'],
      where: 'user_id = ?',
      whereArgs: [userId],
    );
    return rows.map((r) => r['media_id'] as String).toSet();
  }

  Future<void> setFavorite(int userId, String mediaId, bool isFavorite) async {
    final db = await database;
    if (isFavorite) {
      await db.insert(
        'favorites',
        {'user_id': userId, 'media_id': mediaId},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    } else {
      await db.delete(
        'favorites',
        where: 'user_id = ? AND media_id = ?',
        whereArgs: [userId, mediaId],
      );
    }
  }

  // --- User Settings ---

  Future<Map<String, bool>> getUserSettings(int userId) async {
    final db = await database;
    final rows = await db.query(
      'user_settings',
      where: 'user_id = ?',
      whereArgs: [userId],
      limit: 1,
    );
    if (rows.isEmpty) {
      return {'backup_enabled': false, 'auto_sync': true, 'original_quality': true};
    }
    final row = rows.first;
    return {
      'backup_enabled': (row['backup_enabled'] as int? ?? 0) == 1,
      'auto_sync': (row['auto_sync'] as int? ?? 1) == 1,
      'original_quality': (row['original_quality'] as int? ?? 1) == 1,
    };
  }

  Future<void> updateUserSettings(
    int userId, {
    bool? backupEnabled,
    bool? autoSync,
    bool? originalQuality,
  }) async {
    final db = await database;
    final current = await getUserSettings(userId);
    await db.insert(
      'user_settings',
      {
        'user_id': userId,
        'backup_enabled': (backupEnabled ?? current['backup_enabled']!) ? 1 : 0,
        'auto_sync': (autoSync ?? current['auto_sync']!) ? 1 : 0,
        'original_quality': (originalQuality ?? current['original_quality']!) ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }
}
