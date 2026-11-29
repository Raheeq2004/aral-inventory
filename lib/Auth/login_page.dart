import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({
    super.key,
    required this.onApprovedLogin,
    this.onOpenSignUp,
    this.authService,
  });

  final VoidCallback onApprovedLogin;
  final VoidCallback? onOpenSignUp;
  final StaffAuthService? authService;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  late final StaffAuthService _auth = widget.authService ?? StaffAuthService();

  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;

  bool _hasCredentialError = false;
  String? _statusBannerTitle;
  String? _statusBannerMessage;
  bool _isRejectedBanner = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_isSubmitting) return;

    final rawEmail = _emailController.text.trim();
    final password = _passwordController.text;

    if (rawEmail.isEmpty || password.isEmpty) {
      setState(() {
        _hasCredentialError = true;
        _statusBannerTitle = null;
        _statusBannerMessage = null;
        _isRejectedBanner = false;
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _hasCredentialError = false;
      _statusBannerTitle = null;
      _statusBannerMessage = null;
      _isRejectedBanner = false;
    });

    try {
      final result = await _auth.signInWithEmail(
        email: rawEmail,
        password: password,
      );
      if (!mounted) return;

      if (result.status == StaffAccountStatus.approved) {
        widget.onApprovedLogin();
      } else if (result.status == StaffAccountStatus.rejected) {
        setState(() {
          _hasCredentialError = false;
          _isRejectedBanner = true;
          _statusBannerTitle = 'Account not approved';
          _statusBannerMessage =
              'Your request for ${result.email} was declined. Contact your admin for help.';
        });
      } else {
        setState(() {
          _hasCredentialError = false;
          _isRejectedBanner = false;
          _statusBannerTitle = 'Waiting for approval';
          _statusBannerMessage =
              "Your admin hasn't approved ${result.email} yet. Try again later.";
        });
      }
    } on FirebaseAuthException {
      if (!mounted) return;
      setState(() {
        _hasCredentialError = true;
        _statusBannerTitle = null;
        _statusBannerMessage = null;
        _isRejectedBanner = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasCredentialError = true;
        _statusBannerTitle = null;
        _statusBannerMessage = null;
        _isRejectedBanner = false;
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = _hasCredentialError ? Colors.red : AppTheme.borderColor;

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD96B27),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.crop_free,
                          color: Colors.white,
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Welcome back',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textColorPrimary,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Log in to start scanning products and shelves.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppTheme.textColorSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),

                  if (_hasCredentialError) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFDF2F2),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.red.shade300),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: Colors.red,
                            size: 20,
                          ),
                          SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Wrong email or password. Check them and try again.',
                              style: TextStyle(
                                fontSize: 13,
                                color: Color(0xFF991B1B),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  if (_statusBannerMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: _isRejectedBanner
                            ? const Color(0xFFFDF2F2)
                            : const Color(0xFFFFFBEB),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: _isRejectedBanner
                              ? Colors.red.shade300
                              : const Color(0xFFF59E0B),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            _isRejectedBanner
                                ? Icons.block
                                : Icons.hourglass_empty,
                            color: _isRejectedBanner
                                ? Colors.red
                                : const Color(0xFFD97706),
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _statusBannerTitle ?? 'Waiting for approval',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: _isRejectedBanner
                                        ? const Color(0xFF991B1B)
                                        : const Color(0xFF92400E),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _statusBannerMessage!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: _isRejectedBanner
                                        ? const Color(0xFF991B1B)
                                        : const Color(0xFF92400E),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  const Text(
                    'Email',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textColorPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(
                      hintText: 'ahmad.k@aral-inventory.com',
                      prefixIcon: const Icon(Icons.email_outlined, size: 18),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          width: 1.5,
                          color: _hasCredentialError
                              ? Colors.red
                              : AppTheme.primaryColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  const Text(
                    'Password',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.textColorPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _login(),
                    decoration: InputDecoration(
                      hintText: '••••••••',
                      prefixIcon: const Icon(Icons.lock_outline, size: 18),
                      suffixIcon: IconButton(
                        onPressed: () => setState(
                          () => _obscurePassword = !_obscurePassword,
                        ),
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                          size: 18,
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: borderColor),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(
                          width: 1.5,
                          color: _hasCredentialError
                              ? Colors.red
                              : AppTheme.primaryColor,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),

                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _login,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF162B49),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Log in'),
                    ),
                  ),
                  const SizedBox(height: 16),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text(
                        'New here? ',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppTheme.textColorSecondary,
                        ),
                      ),
                      GestureDetector(
                        onTap: _isSubmitting ? null : widget.onOpenSignUp,
                        child: const Text(
                          'Create account',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFD96B27),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
