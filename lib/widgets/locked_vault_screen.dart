import 'package:flutter/material.dart';

import '../models/media_item.dart';
import '../models/user_model.dart';
import '../screens/gallery_picker_screen.dart';
import '../services/auth_service.dart';
import '../services/vault_service.dart';
import 'media_grid_item.dart';
import 'pattern_lock_pad.dart';
import 'photo_details_screen.dart';
import 'vault_lock_setup_dialog.dart';

class LockedVaultScreen extends StatefulWidget {
  final List<MediaItem> lockedItems;
  final List<MediaItem> galleryItems;
  final bool isActiveTab;
  final Future<void> Function(List<MediaItem>) onAddFromGallery;
  final Future<void> Function(MediaItem) onUnlockItem;
  final Future<void> Function(MediaItem) onDeleteVaultItem;
  final Future<void> Function(MediaItem) onToggleFavorite;

  const LockedVaultScreen({
    super.key,
    required this.lockedItems,
    required this.galleryItems,
    this.isActiveTab = true,
    required this.onAddFromGallery,
    required this.onUnlockItem,
    required this.onDeleteVaultItem,
    required this.onToggleFavorite,
  });

  @override
  State<LockedVaultScreen> createState() => _LockedVaultScreenState();
}

class _LockedVaultScreenState extends State<LockedVaultScreen>
    with WidgetsBindingObserver {
  bool _isUnlocked = false;
  bool _loadingConfig = true;
  VaultConfig? _config;
  bool _biometricsAvailable = false;

  // Input state
  String _pin = '';
  bool _showError = false;
  String? _errorMessage;
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;

  // Multi-select inside unlocked vault
  final Set<String> _selectedIds = {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadConfig();
  }

  @override
  void didUpdateWidget(covariant LockedVaultScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Auto-lock when stepping out to another tab
    if (oldWidget.isActiveTab && !widget.isActiveTab) {
      _lockNow();
    } else if (!oldWidget.isActiveTab && widget.isActiveTab) {
      _loadConfig();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _lockNow();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _passwordController.dispose();
    super.dispose();
  }

  void _lockNow() {
    if (!_isUnlocked && _pin.isEmpty && _selectedIds.isEmpty) return;
    if (mounted) {
      setState(() {
        _isUnlocked = false;
        _pin = '';
        _showError = false;
        _errorMessage = null;
        _passwordController.clear();
        _selectedIds.clear();
      });
    }
  }

  Future<void> _loadConfig() async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    final config = await VaultService.instance.getConfig(user.id);
    final bioAvailable = await VaultService.instance.isBiometricsAvailable();
    if (!mounted) return;
    setState(() {
      _config = config;
      _biometricsAvailable = bioAvailable;
      _loadingConfig = false;
    });
  }

  Future<void> _openLockSetup({bool isChangingExisting = false}) async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;
    final saved = await showVaultLockSetupDialog(
      context,
      userId: user.id,
      isChangingExisting: isChangingExisting,
    );
    if (saved) {
      await _loadConfig();
      if (mounted && !isChangingExisting) {
        setState(() {
          _isUnlocked = true;
        });
      }
    }
  }

  Future<void> _verifySecret(String secret) async {
    final user = AuthService.instance.currentUser;
    if (user == null) return;

    final ok = await VaultService.instance.verifySecret(user.id, secret);
    if (!mounted) return;

    if (ok) {
      setState(() {
        _isUnlocked = true;
        _pin = '';
        _showError = false;
        _errorMessage = null;
        _passwordController.clear();
      });
    } else {
      setState(() {
        _showError = true;
        _pin = '';
        _errorMessage = 'Incorrect credentials. Please try again.';
      });
    }
  }

  Future<void> _authenticateWithBiometrics() async {
    final ok = await VaultService.instance.authenticateWithBiometrics();
    if (!mounted) return;

    if (ok) {
      setState(() {
        _isUnlocked = true;
        _pin = '';
        _showError = false;
        _errorMessage = null;
      });
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Fingerprint / Biometric verification failed or cancelled.'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _onDigitPressed(String digit) {
    if (_pin.length < 4) {
      setState(() {
        _pin += digit;
        _showError = false;
        _errorMessage = null;
      });
      if (_pin.length == 4) {
        _verifySecret(_pin);
      }
    }
  }

  void _onDeletePressed() {
    if (_pin.isNotEmpty) {
      setState(() {
        _pin = _pin.substring(0, _pin.length - 1);
        _showError = false;
      });
    }
  }

  Future<void> _openGalleryPicker() async {
    final selected = await Navigator.of(context).push<List<MediaItem>>(
      MaterialPageRoute(
        builder: (context) => GalleryPickerScreen(
          galleryItems: widget.galleryItems,
        ),
      ),
    );
    if (selected != null && selected.isNotEmpty) {
      await widget.onAddFromGallery(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingConfig) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isConfigured = _config?.isConfigured ?? false;

    if (!isConfigured) {
      return _buildSetupPrompt();
    }

    if (!_isUnlocked) {
      return Scaffold(
        appBar: AppBar(
          title: const Row(
            children: [
              Icon(Icons.lock_rounded, color: Colors.amber, size: 22),
              SizedBox(width: 8),
              Text('Locked Folder'),
            ],
          ),
        ),
        body: _buildUnlockView(),
      );
    }

    final isSelectionMode = _selectedIds.isNotEmpty;

    return Scaffold(
      appBar: isSelectionMode
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.close),
                onPressed: () => setState(() => _selectedIds.clear()),
              ),
              title: Text('${_selectedIds.length} selected'),
              actions: [
                IconButton(
                  icon: const Icon(Icons.lock_open_rounded),
                  tooltip: 'Restore to Gallery',
                  onPressed: () async {
                    final selected = widget.lockedItems
                        .where((m) => _selectedIds.contains(m.id))
                        .toList();
                    setState(() => _selectedIds.clear());
                    for (final item in selected) {
                      await widget.onUnlockItem(item);
                    }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  tooltip: 'Delete Permanently',
                  onPressed: () async {
                    final selected = widget.lockedItems
                        .where((m) => _selectedIds.contains(m.id))
                        .toList();
                    setState(() => _selectedIds.clear());
                    for (final item in selected) {
                      await widget.onDeleteVaultItem(item);
                    }
                  },
                ),
              ],
            )
          : AppBar(
              title: const Row(
                children: [
                  Icon(Icons.lock_open_rounded, color: Colors.green, size: 22),
                  SizedBox(width: 8),
                  Text('Locked Folder'),
                ],
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.add_rounded, size: 28),
                  tooltip: 'Add from Gallery',
                  onPressed: _openGalleryPicker,
                ),
                IconButton(
                  icon: const Icon(Icons.settings_outlined),
                  tooltip: 'Security Settings',
                  onPressed: () => _openLockSetup(isChangingExisting: true),
                ),
                IconButton(
                  icon: const Icon(Icons.lock_outline),
                  tooltip: 'Lock now',
                  onPressed: _lockNow,
                ),
              ],
            ),
      body: _buildVaultContent(),
    );
  }

  Widget _buildSetupPrompt() {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.lock_rounded, color: Colors.amber, size: 22),
            SizedBox(width: 8),
            Text('Locked Folder'),
          ],
        ),
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.shield_outlined, size: 60, color: Colors.amber.shade800),
              ),
              const SizedBox(height: 20),
              const Text(
                'Protect Your Private Photos',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              const Text(
                'No lock password is set yet. Choose a Pattern, Text Password, or PIN and optionally enable Fingerprint unlock.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, height: 1.4),
              ),
              const SizedBox(height: 24),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1A73E8),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                onPressed: () => _openLockSetup(),
                icon: const Icon(Icons.lock_outline_rounded),
                label: const Text('Set Up Lock Method', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUnlockView() {
    final lockType = _config?.lockType ?? VaultLockType.pin;
    final canUseBiometrics = (_config?.biometricsEnabled ?? false) && _biometricsAvailable;

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.amber.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.shield_outlined, size: 52, color: Colors.amber.shade800),
              ),
              const SizedBox(height: 18),
              Text(
                lockType == VaultLockType.pattern
                    ? 'Draw Pattern to Unlock'
                    : (lockType == VaultLockType.password
                        ? 'Enter Password to Unlock'
                        : 'Enter PIN to Unlock'),
                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (_errorMessage != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                    textAlign: TextAlign.center,
                  ),
                ),
              const SizedBox(height: 18),

              if (lockType == VaultLockType.pattern) ...[
                PatternLockPad(
                  size: 250,
                  showError: _showError,
                  onPatternComplete: _verifySecret,
                ),
              ] else if (lockType == VaultLockType.password) ...[
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  onSubmitted: _verifySecret,
                  decoration: InputDecoration(
                    labelText: 'Vault Password',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    suffixIcon: IconButton(
                      icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1A73E8),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    ),
                    onPressed: () => _verifySecret(_passwordController.text),
                    child: const Text('Unlock', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ),
              ] else ...[
                // 4-digit PIN dots + keypad
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(4, (index) {
                    final isFilled = index < _pin.length;
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      width: 18,
                      height: 18,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isFilled ? const Color(0xFF1A73E8) : Colors.transparent,
                        border: Border.all(
                          color: _showError
                              ? Colors.red
                              : (isFilled ? const Color(0xFF1A73E8) : Colors.grey),
                          width: 2,
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 32),
                SizedBox(
                  width: 280,
                  child: Column(
                    children: [
                      _buildKeypadRow(['1', '2', '3']),
                      const SizedBox(height: 14),
                      _buildKeypadRow(['4', '5', '6']),
                      const SizedBox(height: 14),
                      _buildKeypadRow(['7', '8', '9']),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          canUseBiometrics
                              ? IconButton(
                                  icon: const Icon(
                                    Icons.fingerprint_rounded,
                                    size: 36,
                                    color: Color(0xFF1A73E8),
                                  ),
                                  onPressed: _authenticateWithBiometrics,
                                  tooltip: 'Use Fingerprint',
                                )
                              : const SizedBox(width: 48),
                          _buildKeypadButton('0'),
                          IconButton(
                            icon: const Icon(Icons.backspace_outlined, size: 28),
                            onPressed: _onDeletePressed,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],

              if (canUseBiometrics && lockType != VaultLockType.pin) ...[
                const SizedBox(height: 22),
                OutlinedButton.icon(
                  onPressed: _authenticateWithBiometrics,
                  icon: const Icon(Icons.fingerprint_rounded, size: 24),
                  label: const Text('Unlock with Fingerprint'),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
                  ),
                ),
              ],

              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKeypadRow(List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: digits.map(_buildKeypadButton).toList(),
    );
  }

  Widget _buildKeypadButton(String digit) {
    return InkWell(
      onTap: () => _onDigitPressed(digit),
      borderRadius: BorderRadius.circular(40),
      child: Container(
        width: 70,
        height: 70,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.white.withValues(alpha: 0.08)
              : Colors.grey.shade200,
        ),
        alignment: Alignment.center,
        child: Text(
          digit,
          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Widget _buildVaultContent() {
    if (widget.lockedItems.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_outline_rounded, size: 72, color: Colors.grey.shade400),
              const SizedBox(height: 16),
              const Text(
                'Locked Folder is empty',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Tap the + icon above to choose photos or videos from your gallery and move them here securely.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: _openGalleryPicker,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add from Gallery'),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      padding: const EdgeInsets.fromLTRB(2, 2, 2, 100),
      physics: const BouncingScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 2,
        mainAxisSpacing: 2,
      ),
      itemCount: widget.lockedItems.length,
      itemBuilder: (context, index) {
        final item = widget.lockedItems[index];
        final isSelected = _selectedIds.contains(item.id);
        final isSelectionMode = _selectedIds.isNotEmpty;

        return MediaGridItem(
          item: item,
          isSelected: isSelected,
          isSelectionMode: isSelectionMode,
          onLongPress: () {
            setState(() {
              if (isSelected) {
                _selectedIds.remove(item.id);
              } else {
                _selectedIds.add(item.id);
              }
            });
          },
          onTap: () {
            if (isSelectionMode) {
              setState(() {
                if (isSelected) {
                  _selectedIds.remove(item.id);
                } else {
                  _selectedIds.add(item.id);
                }
              });
              return;
            }
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => PhotoDetailsScreen(
                  mediaList: widget.lockedItems,
                  initialIndex: index,
                  isVaultMode: true,
                  onUnlockItem: widget.onUnlockItem,
                  onDeleteItem: widget.onDeleteVaultItem,
                  onToggleFavorite: widget.onToggleFavorite,
                ),
              ),
            );
          },
        );
      },
    );
  }
}
