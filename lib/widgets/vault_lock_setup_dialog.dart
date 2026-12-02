import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../services/vault_service.dart';
import 'pattern_lock_pad.dart';

/// Prompts the user to choose and configure a Locked Folder lock method
/// (Pattern, Text Password, or PIN) + optional Fingerprint/Biometric unlock.
/// Returns `true` if setup was completed and saved, `false`/`null` if cancelled.
Future<bool> showVaultLockSetupDialog(
  BuildContext context, {
  required int userId,
  bool isChangingExisting = false,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _VaultLockSetupSheet(
      userId: userId,
      isChangingExisting: isChangingExisting,
    ),
  );
  return result == true;
}

class _VaultLockSetupSheet extends StatefulWidget {
  final int userId;
  final bool isChangingExisting;

  const _VaultLockSetupSheet({
    required this.userId,
    required this.isChangingExisting,
  });

  @override
  State<_VaultLockSetupSheet> createState() => _VaultLockSetupSheetState();
}

class _VaultLockSetupSheetState extends State<_VaultLockSetupSheet> {
  VaultLockType _selectedType = VaultLockType.pattern;
  bool _enableBiometrics = true;
  bool _biometricsSupported = false;

  // Step state
  String? _firstSecret;
  String? _error;
  bool _saving = false;

  // PIN / Password controllers
  final TextEditingController _pinController = TextEditingController();
  final TextEditingController _pinConfirmController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _passwordConfirmController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    final available = await VaultService.instance.isBiometricsAvailable();
    if (mounted) {
      setState(() {
        _biometricsSupported = available;
        _enableBiometrics = available;
      });
    }
  }

  @override
  void dispose() {
    _pinController.dispose();
    _pinConfirmController.dispose();
    _passwordController.dispose();
    _passwordConfirmController.dispose();
    super.dispose();
  }

  Future<void> _saveLock(String secret) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    await VaultService.instance.saveLockSetup(
      userId: widget.userId,
      lockType: _selectedType,
      secret: secret,
      biometricsEnabled: _enableBiometrics,
    );
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  void _onPatternEntered(String pattern) {
    final dotCount = pattern.split('-').length;
    if (dotCount < 4) {
      setState(() {
        _error = 'Connect at least 4 dots for your pattern.';
      });
      return;
    }

    if (_firstSecret == null) {
      setState(() {
        _firstSecret = pattern;
        _error = null;
      });
    } else if (_firstSecret == pattern) {
      _saveLock(pattern);
    } else {
      setState(() {
        _firstSecret = null;
        _error = 'Patterns did not match. Draw your new pattern again.';
      });
    }
  }

  void _submitPinOrPassword() {
    if (_selectedType == VaultLockType.pin) {
      final p1 = _pinController.text.trim();
      final p2 = _pinConfirmController.text.trim();
      if (p1.length != 4 || int.tryParse(p1) == null) {
        setState(() => _error = 'Enter a 4-digit numeric PIN.');
        return;
      }
      if (p1 != p2) {
        setState(() => _error = 'PIN codes do not match.');
        return;
      }
      _saveLock(p1);
    } else if (_selectedType == VaultLockType.password) {
      final pw1 = _passwordController.text;
      final pw2 = _passwordConfirmController.text;
      if (pw1.length < 4) {
        setState(() => _error = 'Password must be at least 4 characters.');
        return;
      }
      if (pw1 != pw2) {
        setState(() => _error = 'Passwords do not match.');
        return;
      }
      _saveLock(pw1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                const Icon(Icons.lock_outline_rounded, color: Color(0xFF1A73E8)),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.isChangingExisting
                        ? 'Update Locked Folder Security'
                        : 'Set Up Locked Folder Security',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Choose how to protect your Locked Folder. You can also unlock with fingerprint.',
              style: TextStyle(fontSize: 13, color: Colors.grey),
            ),
            const SizedBox(height: 16),

            // Method selector (Pattern | Password | PIN)
            SegmentedButton<VaultLockType>(
              segments: const [
                ButtonSegment(
                  value: VaultLockType.pattern,
                  label: Text('Pattern'),
                  icon: Icon(Icons.pattern_rounded, size: 18),
                ),
                ButtonSegment(
                  value: VaultLockType.password,
                  label: Text('Password'),
                  icon: Icon(Icons.password_rounded, size: 18),
                ),
                ButtonSegment(
                  value: VaultLockType.pin,
                  label: Text('PIN'),
                  icon: Icon(Icons.pin_outlined, size: 18),
                ),
              ],
              selected: {_selectedType},
              onSelectionChanged: (selection) {
                setState(() {
                  _selectedType = selection.first;
                  _firstSecret = null;
                  _error = null;
                });
              },
            ),

            const SizedBox(height: 16),

            if (_error != null)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.redAccent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
              ),

            if (_selectedType == VaultLockType.pattern) ...[
              Text(
                _firstSecret == null
                    ? 'Draw your unlock pattern (at least 4 dots)'
                    : 'Draw the same pattern again to confirm',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              const SizedBox(height: 10),
              Center(
                child: PatternLockPad(
                  size: 220,
                  showError: _error != null,
                  onPatternComplete: _onPatternEntered,
                ),
              ),
            ] else if (_selectedType == VaultLockType.pin) ...[
              TextField(
                controller: _pinController,
                keyboardType: TextInputType.number,
                maxLength: 4,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Enter 4-digit PIN',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _pinConfirmController,
                keyboardType: TextInputType.number,
                maxLength: 4,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: 'Confirm 4-digit PIN',
                  border: OutlineInputBorder(),
                ),
              ),
            ] else ...[
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Enter Vault Password',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _passwordConfirmController,
                obscureText: _obscurePassword,
                decoration: const InputDecoration(
                  labelText: 'Confirm Vault Password',
                  border: OutlineInputBorder(),
                ),
              ),
            ],

            const SizedBox(height: 10),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(Icons.fingerprint_rounded, color: Color(0xFF1A73E8)),
              title: const Text('Unlock with Fingerprint / Biometrics'),
              subtitle: Text(
                _biometricsSupported
                    ? 'Use device biometric sensor as a quick unlock option'
                    : 'Enable when biometric hardware is available on device',
                style: const TextStyle(fontSize: 12),
              ),
              value: _enableBiometrics,
              onChanged: (val) => setState(() => _enableBiometrics = val),
            ),

            const SizedBox(height: 12),

            if (_selectedType != VaultLockType.pattern)
              ElevatedButton(
                onPressed: _saving ? null : _submitPinOrPassword,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF1A73E8),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 48),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Save Lock Method', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
          ],
        ),
      ),
    );
  }
}
