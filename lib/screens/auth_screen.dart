import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../widgets/google_photos_logo.dart';
import 'main_navigation_screen.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true;
  bool _obscurePassword = true;
  bool _agreeToTerms = true;
  bool _isSubmitting = false;
  String? _errorMessage;

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _submitAuth() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    final result = _isLogin
        ? await AuthService.instance.login(
            email: _emailController.text,
            password: _passwordController.text,
            agreedToTerms: _agreeToTerms,
          )
        : await AuthService.instance.signUp(
            fullName: _nameController.text,
            email: _emailController.text,
            password: _passwordController.text,
            agreedToTerms: _agreeToTerms,
          );

    if (!mounted) return;

    setState(() {
      _isSubmitting = false;
    });

    if (result.success) {
      Navigator.of(context).pushReplacement(
        PageRouteBuilder(
          pageBuilder: (context, anim, secAnim) => const MainNavigationScreen(),
          transitionsBuilder: (context, anim, secAnim, child) {
            return FadeTransition(opacity: anim, child: child);
          },
          transitionDuration: const Duration(milliseconds: 400),
        ),
      );
    } else {
      setState(() {
        _errorMessage = result.errorMessage ?? 'Authentication failed.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgInputColor = isDark ? const Color(0xFF1E2024) : const Color(0xFFF1F3F4);
    final borderColor = isDark ? const Color(0xFF303338) : const Color(0xFFE0E3E7);
    final primaryButtonColor = isDark ? Colors.white : const Color(0xFF1F1F1F);
    final primaryButtonTextColor = isDark ? const Color(0xFF1F1F1F) : Colors.white;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF121212) : Colors.white,
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (Navigator.of(context).canPop())
                GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E2024) : const Color(0xFFF1F3F4),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.chevron_left_rounded,
                      color: isDark ? Colors.white : const Color(0xFF1F1F1F),
                      size: 28,
                    ),
                  ),
                ),

              const SizedBox(height: 18),

              Center(
                child: Column(
                  children: [
                    const GooglePhotosLogo(size: 48),
                    const SizedBox(height: 12),
                    Text(
                      'Secure Photos',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF1F1F1F),
                        letterSpacing: -0.6,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _isLogin
                          ? 'Log in to your private gallery vault'
                          : 'Create your local encrypted vault account',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: isDark ? Colors.white60 : const Color(0xFF5F6368),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              // Segmented Toggle Pill (Log in | Sign up)
              Center(
                child: Container(
                  width: 270,
                  height: 48,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E2024) : const Color(0xFFF1F3F4),
                    borderRadius: BorderRadius.circular(26),
                  ),
                  child: Row(
                    children: [
                      _buildTogglePill(
                        label: 'Log in',
                        active: _isLogin,
                        isDark: isDark,
                        onTap: () => setState(() {
                          _isLogin = true;
                          _errorMessage = null;
                        }),
                      ),
                      _buildTogglePill(
                        label: 'Sign up',
                        active: !_isLogin,
                        isDark: isDark,
                        onTap: () => setState(() {
                          _isLogin = false;
                          _errorMessage = null;
                        }),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 24),

              if (_errorMessage != null)
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 18),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _errorMessage!,
                          style: const TextStyle(color: Colors.redAccent, fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),

              if (!_isLogin) ...[
                _buildFieldLabel('Full Name', isDark),
                const SizedBox(height: 8),
                _buildInputBox(
                  bgInputColor: bgInputColor,
                  borderColor: borderColor,
                  child: TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      hintText: 'Enter your full name',
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],

              _buildFieldLabel('Email Address', isDark),
              const SizedBox(height: 8),
              _buildInputBox(
                bgInputColor: bgInputColor,
                borderColor: borderColor,
                child: TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    border: InputBorder.none,
                    hintText: 'name@example.com',
                  ),
                ),
              ),

              const SizedBox(height: 20),

              _buildFieldLabel('Password', isDark),
              const SizedBox(height: 8),
              _buildInputBox(
                bgInputColor: bgInputColor,
                borderColor: borderColor,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _passwordController,
                        obscureText: _obscurePassword,
                        onSubmitted: (_) => _submitAuth(),
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: _isLogin ? 'Enter your password' : 'Minimum 6 characters',
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: Colors.grey,
                        size: 20,
                      ),
                      onPressed: () {
                        setState(() {
                          _obscurePassword = !_obscurePassword;
                        });
                      },
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 16),

              Row(
                children: [
                  Checkbox(
                    value: _agreeToTerms,
                    activeColor: const Color(0xFF1F1F1F),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
                    onChanged: (val) {
                      setState(() {
                        _agreeToTerms = val ?? false;
                      });
                    },
                  ),
                  Expanded(
                    child: RichText(
                      text: TextSpan(
                        text: 'I agree with ',
                        style: TextStyle(
                          fontSize: 13.5,
                          color: isDark ? Colors.white70 : const Color(0xFF4B5563),
                        ),
                        children: [
                          TextSpan(
                            text: 'Terms, Privacy Policy.',
                            style: TextStyle(
                              color: isDark ? Colors.white : const Color(0xFF1F1F1F),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitAuth,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryButtonColor,
                    foregroundColor: primaryButtonTextColor,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 1,
                  ),
                  child: _isSubmitting
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: primaryButtonTextColor,
                          ),
                        )
                      : Text(
                          _isLogin ? 'Log In' : 'Sign Up',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                ),
              ),

              const SizedBox(height: 28),

              Center(
                child: GestureDetector(
                  onTap: () {
                    setState(() {
                      _isLogin = !_isLogin;
                      _errorMessage = null;
                    });
                  },
                  child: RichText(
                    text: TextSpan(
                      text: _isLogin ? 'Create New Account? ' : 'Already have an account? ',
                      style: TextStyle(
                        fontSize: 13.5,
                        color: isDark ? Colors.white60 : const Color(0xFF6B7280),
                      ),
                      children: [
                        TextSpan(
                          text: _isLogin ? 'Sign up' : 'Log in',
                          style: TextStyle(
                            color: isDark ? Colors.white : const Color(0xFF1F1F1F),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTogglePill({
    required String label,
    required bool active,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          decoration: BoxDecoration(
            color: active
                ? (isDark ? const Color(0xFF2E3036) : Colors.white)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(22),
            boxShadow: active
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [],
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              color: active
                  ? (isDark ? Colors.white : const Color(0xFF1F1F1F))
                  : (isDark ? Colors.white60 : const Color(0xFF5F6368)),
              fontWeight: FontWeight.bold,
              fontSize: 14.5,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFieldLabel(String label, bool isDark) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        color: isDark ? Colors.white70 : const Color(0xFF1F2937),
      ),
    );
  }

  Widget _buildInputBox({
    required Color bgInputColor,
    required Color borderColor,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: bgInputColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: child,
    );
  }
}
