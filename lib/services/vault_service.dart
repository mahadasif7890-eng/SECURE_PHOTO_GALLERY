import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

import '../models/media_item.dart';
import '../models/user_model.dart';
import 'database_service.dart';
import 'gallery_service.dart';

class VaultMoveResult {
  final int movedCount;
  final int failedCount;
  final String? errorMessage;

  const VaultMoveResult({
    required this.movedCount,
    required this.failedCount,
    this.errorMessage,
  });
}

class VaultService {
  VaultService._();
  static final VaultService instance = VaultService._();

  final LocalAuthentication _localAuth = LocalAuthentication();

  Future<VaultConfig> getConfig(int userId) {
    return DatabaseService.instance.getVaultConfig(userId);
  }

  Future<void> saveLockSetup({
    required int userId,
    required VaultLockType lockType,
    required String secret,
    required bool biometricsEnabled,
  }) {
    return DatabaseService.instance.saveVaultConfig(
      userId: userId,
      lockType: lockType,
      secret: secret,
      biometricsEnabled: biometricsEnabled,
    );
  }

  Future<void> setBiometricsEnabled(int userId, bool enabled) {
    return DatabaseService.instance.setBiometricsEnabled(userId, enabled);
  }

  Future<bool> verifySecret(int userId, String secret) {
    return DatabaseService.instance.verifyVaultSecret(userId, secret);
  }

  Future<bool> isBiometricsAvailable() async {
    if (kIsWeb) return false;
    try {
      final canCheck = await _localAuth.canCheckBiometrics;
      final isSupported = await _localAuth.isDeviceSupported();
      if (!canCheck && !isSupported) return false;
      final enrolled = await _localAuth.getAvailableBiometrics();
      return enrolled.isNotEmpty || isSupported;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticateWithBiometrics() async {
    if (kIsWeb) return false;
    try {
      return await _localAuth.authenticate(
        localizedReason: 'Authenticate to unlock your Locked Folder',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } on LocalAuthException catch (e) {
      debugPrint('Biometric auth failed: ${e.code} ${e.description}');
      return false;
    } on PlatformException catch (e) {
      debugPrint('Biometric platform exception: ${e.code} ${e.message}');
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<Directory> _userVaultDir(int userId) async {
    final appDir = await getApplicationDocumentsDirectory();
    final vaultDir = Directory(p.join(appDir.path, 'locked_vault', 'user_$userId'));
    if (!await vaultDir.exists()) {
      await vaultDir.create(recursive: true);
    }
    return vaultDir;
  }

  Future<List<MediaItem>> getVaultItems(int userId) {
    return DatabaseService.instance.getVaultItems(userId);
  }

  /// Moves [items] strictly from the device gallery into the private Locked Folder.
  /// Copies to private app storage, removes the original from the device gallery,
  /// and rolls back the copy if gallery deletion is cancelled by the user/OS.
  Future<VaultMoveResult> moveToVault({
    required int userId,
    required List<MediaItem> items,
  }) async {
    if (items.isEmpty) {
      return const VaultMoveResult(movedCount: 0, failedCount: 0);
    }

    final vaultDir = await _userVaultDir(userId);
    final List<({MediaItem item, File copiedFile, String vaultId})> staged = [];
    int failed = 0;

    for (final item in items) {
      try {
        File? sourceFile;
        if (item.assetEntity != null) {
          sourceFile = await item.assetEntity!.originFile ?? await item.assetEntity!.file;
        } else if (item.localFilePath != null) {
          sourceFile = File(item.localFilePath!);
        }

        if (sourceFile == null || !await sourceFile.exists()) {
          failed++;
          continue;
        }

        final ext = p.extension(sourceFile.path).isNotEmpty
            ? p.extension(sourceFile.path)
            : (item.isVideo ? '.mp4' : '.jpg');
        final vaultId = 'vault_${DateTime.now().microsecondsSinceEpoch}_${item.id.hashCode.abs()}';
        final targetPath = p.join(vaultDir.path, '$vaultId$ext');
        final copiedFile = await sourceFile.copy(targetPath);

        final bytesLen = await copiedFile.length();
        final sizeText = _formatBytes(bytesLen);

        staged.add((
          item: item.copyWith(size: sizeText),
          copiedFile: copiedFile,
          vaultId: vaultId,
        ));
      } catch (e) {
        debugPrint('Error staging item to vault: $e');
        failed++;
      }
    }

    if (staged.isEmpty) {
      return VaultMoveResult(
        movedCount: 0,
        failedCount: failed,
        errorMessage: 'Could not read selected media files.',
      );
    }

    // Delete originals from device gallery so items are moved, not duplicated
    final deviceIdsToDelete = staged
        .where((s) => s.item.assetEntity != null)
        .map((s) => s.item.assetEntity!.id)
        .toList();

    Set<String> deletedDeviceIds = {};
    if (deviceIdsToDelete.isNotEmpty) {
      try {
        final deleted = await GalleryService.instance.deleteDeviceAssets(deviceIdsToDelete);
        deletedDeviceIds = deleted.toSet();
      } catch (e) {
        debugPrint('Error deleting originals from gallery: $e');
      }
    }

    int movedCount = 0;
    for (final entry in staged) {
      final wasDeviceAsset = entry.item.assetEntity != null;
      if (wasDeviceAsset && !deletedDeviceIds.contains(entry.item.assetEntity!.id)) {
        // User cancelled OS delete permission or OS refused deletion -> roll back copy
        try {
          if (await entry.copiedFile.exists()) {
            await entry.copiedFile.delete();
          }
        } catch (_) {}
        failed++;
        continue;
      }

      final vaultItem = entry.item.copyWith(
        id: entry.vaultId,
        localFilePath: entry.copiedFile.path,
        isVaultItem: true,
        isLocked: true,
        location: 'Locked Folder',
      );
      await DatabaseService.instance.insertVaultItem(
        userId: userId,
        item: vaultItem,
      );
      movedCount++;
    }

    return VaultMoveResult(
      movedCount: movedCount,
      failedCount: failed,
      errorMessage: movedCount == 0 && failed > 0
          ? 'Move cancelled or permission denied by system.'
          : null,
    );
  }

  /// Restores a vault item back into the public device gallery and removes it from vault.
  Future<bool> restoreFromVault({
    required int userId,
    required MediaItem vaultItem,
  }) async {
    if (vaultItem.localFilePath == null) return false;
    final file = File(vaultItem.localFilePath!);
    if (!await file.exists()) {
      await DatabaseService.instance.deleteVaultItem(vaultItem.id);
      return false;
    }

    try {
      if (!kIsWeb && (Platform.isAndroid || Platform.isIOS)) {
        if (vaultItem.isVideo) {
          await PhotoManager.editor.saveVideo(
            file,
            title: vaultItem.title,
            creationDate: vaultItem.dateTime,
          );
        } else {
          await PhotoManager.editor.saveImageWithPath(
            file.path,
            title: vaultItem.title,
            creationDate: vaultItem.dateTime,
          );
        }
      }

      await file.delete();
      await DatabaseService.instance.deleteVaultItem(vaultItem.id);
      return true;
    } catch (e) {
      debugPrint('Failed to restore item from vault: $e');
      return false;
    }
  }

  Future<void> deletePermanently(MediaItem vaultItem) async {
    if (vaultItem.localFilePath != null) {
      final file = File(vaultItem.localFilePath!);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await DatabaseService.instance.deleteVaultItem(vaultItem.id);
  }

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
