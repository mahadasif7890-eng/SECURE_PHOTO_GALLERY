import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/vault_service.dart';
import '../widgets/vault_lock_setup_dialog.dart';
import 'auth_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _backupEnabled = false;
  bool _biometricsEnabled = false;
  bool _autoSync = true;
  bool _highQualityBackup = true;
  VaultLockType _lockType = VaultLockType.none;
  int _vaultCount = 0;

  @override
  void initState() {
    super.initState();
    _loadAccountState();
  }

  Future<void> _loadAccountState() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    final config = await VaultService.instance.getConfig(user.id);
    final vaultItems = await VaultService.instance.getVaultItems(user.id);
    final settings = await DatabaseService.instance.getUserSettings(user.id);

    if (!mounted) return;
    setState(() {
      _lockType = config.lockType;
      _biometricsEnabled = config.biometricsEnabled;
      _vaultCount = vaultItems.length;
      _backupEnabled = settings['backup_enabled'] ?? false;
      _autoSync = settings['auto_sync'] ?? true;
      _highQualityBackup = settings['original_quality'] ?? true;
    });
  }

  Future<void> _toggleBiometrics(bool value) async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    if (_lockType == VaultLockType.none) {
      final configured = await showVaultLockSetupDialog(context, userId: user.id);
      if (configured) {
        await _loadAccountState();
      }
      return;
    }

    await VaultService.instance.setBiometricsEnabled(user.id, value);
    if (mounted) {
      setState(() => _biometricsEnabled = value);
    }
  }

  Future<void> _changeVaultLock() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    final updated = await showVaultLockSetupDialog(
      context,
      userId: user.id,
      isChangingExisting: _lockType != VaultLockType.none,
    );
    if (updated) {
      await _loadAccountState();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Locked Folder security updated')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E1E1E) : const Color(0xFFF8F9FA);
    final borderColor = isDark ? const Color(0xFF333333) : const Color(0xFFE5E7EB);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Account & Profile'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Column(
          children: [
            // User Header Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: cardColor,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: [Color(0xFF8E24AA), Color(0xFFD81B60)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      user?.initial ?? 'U',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 36,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    user?.fullName ?? 'Gallery User',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    user?.email ?? 'Not signed in',
                    style: const TextStyle(color: Colors.grey, fontSize: 13.5),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF34A853).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.verified_user_rounded, color: Color(0xFF34A853), size: 16),
                        const SizedBox(width: 6),
                        Text(
                          _lockType == VaultLockType.none
                              ? 'Vault Lock Not Configured'
                              : 'Locked Folder: ${_lockType.displayLabel} ($_vaultCount items)',
                          style: const TextStyle(
                            color: Color(0xFF34A853),
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Security & Privacy Settings
            _buildSectionHeader('Security & Privacy'),
            _buildSettingsGroup(
              cardColor: cardColor,
              borderColor: borderColor,
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint_rounded, color: Color(0xFF1A73E8)),
                  title: const Text('Biometric Unlock'),
                  subtitle: const Text('Use Fingerprint / Face ID for Locked Folder'),
                  value: _biometricsEnabled,
                  onChanged: _toggleBiometrics,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.lock_reset_rounded, color: Color(0xFF34A853)),
                  title: Text(
                    _lockType == VaultLockType.none
                        ? 'Set Up Vault Lock'
                        : 'Change Vault Lock (${_lockType.displayLabel})',
                  ),
                  subtitle: const Text('Choose Pattern, Text Password, or PIN'),
                  trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: Colors.grey),
                  onTap: _changeVaultLock,
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.vpn_key_outlined, color: Color(0xFFFBBC05)),
                  title: const Text('Local SQLite & Private Vault'),
                  subtitle: const Text('Salted credential hashing & isolated app storage'),
                  trailing: const Icon(Icons.check_circle, color: Colors.green, size: 18),
                ),
              ],
            ),

            const SizedBox(height: 20),

            // Backup & Sync
            _buildSectionHeader('Cloud & Sync'),
            _buildSettingsGroup(
              cardColor: cardColor,
              borderColor: borderColor,
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.cloud_upload_outlined, color: Color(0xFF4285F4)),
                  title: const Text('Cloud Backup'),
                  subtitle: const Text('Automatic backup preference'),
                  value: _backupEnabled,
                  onChanged: (val) async {
                    setState(() => _backupEnabled = val);
                    if (user != null) {
                      await DatabaseService.instance.updateUserSettings(
                        user.id,
                        backupEnabled: val,
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.sync_rounded, color: Color(0xFF8E24AA)),
                  title: const Text('Auto-sync on Wi-Fi'),
                  subtitle: const Text('Save cellular data while uploading'),
                  value: _autoSync,
                  onChanged: (val) async {
                    setState(() => _autoSync = val);
                    if (user != null) {
                      await DatabaseService.instance.updateUserSettings(
                        user.id,
                        autoSync: val,
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                SwitchListTile(
                  secondary: const Icon(Icons.high_quality_outlined, color: Color(0xFFEA4335)),
                  title: const Text('Original Quality Upload'),
                  subtitle: const Text('Preserve full resolution and EXIF data'),
                  value: _highQualityBackup,
                  onChanged: (val) async {
                    setState(() => _highQualityBackup = val);
                    if (user != null) {
                      await DatabaseService.instance.updateUserSettings(
                        user.id,
                        originalQuality: val,
                      );
                    }
                  },
                ),
              ],
            ),

            const SizedBox(height: 24),

            // Log Out Button
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                onPressed: () => _showLogoutDialog(context),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.redAccent,
                  side: const BorderSide(color: Colors.redAccent),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.logout_rounded, size: 18),
                    SizedBox(width: 8),
                    Text('Log Out from Gallery', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
    );
  }

  Widget _buildSettingsGroup({
    required Color cardColor,
    required Color borderColor,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Column(children: children),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Log out?'),
        content: const Text('Are you sure you want to log out from Secure Photo Gallery?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              Navigator.pop(dialogContext);
              await AuthService.instance.logout();
              if (!context.mounted) return;
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (context) => const AuthScreen()),
                (route) => false,
              );
            },
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
  }
}
