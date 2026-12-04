import 'dart:async';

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
  bool _isGoogleSubmitting = false;
  int _googleAttemptId = 0;

  bool _hasCredentialError = false;
  String? _statusBannerTitle;
  String? _statusBannerMessage;
  bool _isRejectedBanner = false;
  bool _isSuccessBanner = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _cancelGoogleSpinner() {
    if (_isGoogleSubmitting) {
      _googleAttemptId++;
      setState(() => _isGoogleSubmitting = false);
    }
  }

  void _clearBanners() {
    _hasCredentialError = false;
    _statusBannerTitle = null;
    _statusBannerMessage = null;
    _isRejectedBanner = false;
    _isSuccessBanner = false;
  }

  void _handleSessionResult(StaffSessionResult result) {
    if (result.status == StaffAccountStatus.approved) {
      widget.onApprovedLogin();
    } else if (result.status == StaffAccountStatus.rejected) {
      setState(() {
        _clearBanners();
        _isRejectedBanner = true;
        _statusBannerTitle = 'Account not approved';
        _statusBannerMessage =
            'Your request for ${result.email} was declined. Contact your admin for help.';
      });
    } else {
      setState(() {
        _clearBanners();
        _statusBannerTitle = result.isNewUser
            ? 'Request sent for approval'
            : 'Waiting for approval';
        _statusBannerMessage = result.isNewUser
            ? 'Your account for ${result.email} was created. Your admin must approve it before you can log in.'
            : "Your admin hasn't approved ${result.email} yet. Try again later.";
      });
    }
  }

  Future<void> _login() async {
    if (_isSubmitting) return;
    _cancelGoogleSpinner();

    final rawEmail = _emailController.text.trim();
    final password = _passwordController.text;

    if (rawEmail.isEmpty || password.isEmpty) {
      setState(() {
        _clearBanners();
        _hasCredentialError = true;
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _clearBanners();
    });

    try {
      final result = await _auth.signInWithEmail(
        email: rawEmail,
        password: password,
      );
      if (!mounted) return;
      _handleSessionResult(result);
    } on FirebaseAuthException {
      if (!mounted) return;
      setState(() {
        _clearBanners();
        _hasCredentialError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _clearBanners();
        _hasCredentialError = true;
      });
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _loginWithGoogle() async {
    if (_isGoogleSubmitting) return;

    final int attemptId = ++_googleAttemptId;
    setState(() {
      _isGoogleSubmitting = true;
      _clearBanners();
    });

    try {
      final result = await _auth.signInWithGoogle().timeout(
        const Duration(seconds: 5),
      );
      if (!mounted || attemptId != _googleAttemptId || result == null) return;
      _handleSessionResult(result);
    } on TimeoutException {
      if (!mounted || attemptId != _googleAttemptId) return;
    } on FirebaseAuthException catch (e) {
      if (!mounted || attemptId != _googleAttemptId) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Google sign-in failed.')),
      );
    } catch (_) {
      if (!mounted || attemptId != _googleAttemptId) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not sign in with Google. Try again.'),
        ),
      );
    } finally {
      if (mounted && attemptId == _googleAttemptId) {
        setState(() => _isGoogleSubmitting = false);
      }
    }
  }

  Future<void> _openForgotPasswordDialog() async {
    final resetController = TextEditingController(
      text: _emailController.text.trim(),
    );
    final formKey = GlobalKey<FormState>();
    bool isSending = false;
    String? dialogError;

    final sentEmail = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> submitReset() async {
              if (isSending) return;
              if (!formKey.currentState!.validate()) return;

              setDialogState(() {
                isSending = true;
                dialogError = null;
              });

              final targetEmail = resetController.text.trim().toLowerCase();
              try {
                await _auth.sendPasswordResetEmail(targetEmail);
                if (dialogContext.mounted) {
                  Navigator.of(dialogContext).pop(targetEmail);
                }
              } on FirebaseAuthException catch (e) {
                setDialogState(() {
                  isSending = false;
                  dialogError = e.code == 'invalid-email'
                      ? 'Please enter a valid email address.'
                      : (e.message ?? 'Could not send reset link.');
                });
              } catch (_) {
                setDialogState(() {
                  isSending = false;
                  dialogError = 'Something went wrong. Please try again.';
                });
              }
            }

            return AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              title: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD96B27).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.lock_reset,
                      color: Color(0xFFD96B27),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'Reset password',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
                ],
              ),
              content: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      "Enter your account email and we'll send you a link to reset your password.",
                      style: TextStyle(
                        fontSize: 13,
                        color: AppTheme.textColorSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: resetController,
                      keyboardType: TextInputType.emailAddress,
                      autofocus: true,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => submitReset(),
                      validator: (v) {
                        final email = (v ?? '').trim();
                        if (email.isEmpty) return 'Enter your email';
                        if (!email.contains('@') || !email.contains('.')) {
                          return 'Enter a valid email address';
                        }
                        return null;
                      },
                      decoration: InputDecoration(
                        hintText: 'email@gmail.com',
                        prefixIcon: const Icon(Icons.email_outlined, size: 18),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    if (dialogError != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        dialogError!,
                        style: const TextStyle(fontSize: 12, color: Colors.red),
                      ),
                    ],
                  ],
                ),
              ),
              actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              actions: [
                TextButton(
                  onPressed: isSending
                      ? null
                      : () => Navigator.of(dialogContext).pop(),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(color: AppTheme.textColorSecondary),
                  ),
                ),
                ElevatedButton(
                  onPressed: isSending ? null : submitReset,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF162B49),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: isSending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Send reset link'),
                ),
              ],
            );
          },
        );
      },
    );

    resetController.dispose();

    if (sentEmail != null && mounted) {
      setState(() {
        _clearBanners();
        _isSuccessBanner = true;
        _statusBannerTitle = 'Password reset email sent';
        _statusBannerMessage =
            'If an account exists for $sentEmail, check your inbox (and spam folder) for reset instructions.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final borderColor = _hasCredentialError ? Colors.red : AppTheme.borderColor;

    final Color bannerBgColor = _isRejectedBanner
        ? const Color(0xFFFDF2F2)
        : _isSuccessBanner
        ? const Color(0xFFF0FDF4)
        : const Color(0xFFFFFBEB);

    final Color bannerBorderColor = _isRejectedBanner
        ? Colors.red.shade300
        : _isSuccessBanner
        ? Colors.green.shade300
        : const Color(0xFFF59E0B);

    final Color bannerTextColor = _isRejectedBanner
        ? const Color(0xFF991B1B)
        : _isSuccessBanner
        ? const Color(0xFF166534)
        : const Color(0xFF92400E);

    final IconData bannerIcon = _isRejectedBanner
        ? Icons.block
        : _isSuccessBanner
        ? Icons.mark_email_read_outlined
        : Icons.hourglass_empty;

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
                              'Sign in',
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.textColorPrimary,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Please login to continue to your account.',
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
                        color: bannerBgColor,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: bannerBorderColor),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            bannerIcon,
                            color: _isRejectedBanner
                                ? Colors.red
                                : _isSuccessBanner
                                ? Colors.green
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
                                    color: bannerTextColor,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _statusBannerMessage!,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: bannerTextColor,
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
                      hintText: 'Enter your email address',
                      hintStyle: const TextStyle(color: Colors.grey),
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

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Flexible(
                        child: Text(
                          'Password',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.textColorPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: _isSubmitting ? null : _openForgotPasswordDialog,
                        child: const Text(
                          'Forgot password?',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFD96B27),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _passwordController,
                    obscureText: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _login(),
                    decoration: InputDecoration(
                      hintText: '••••••••',
                      hintStyle: const TextStyle(color: Colors.grey),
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
                    children: [
                      Expanded(child: Divider(color: AppTheme.borderColor)),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text(
                          'OR',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.6,
                            color: AppTheme.textColorSecondary,
                          ),
                        ),
                      ),
                      Expanded(child: Divider(color: AppTheme.borderColor)),
                    ],
                  ),
                  const SizedBox(height: 16),

                  SizedBox(
                    height: 48,
                    child: OutlinedButton(
                      onPressed: (_isSubmitting || _isGoogleSubmitting)
                          ? null
                          : _loginWithGoogle,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: AppTheme.textColorPrimary,
                        side: BorderSide(color: AppTheme.borderColor),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _isGoogleSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF162B49),
                              ),
                            )
                          : const Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _GoogleLogoBadge(),
                                SizedBox(width: 10),
                                Flexible(
                                  child: Text(
                                    'Continue with Google',
                                    overflow: TextOverflow.ellipsis,
                                    softWrap: false,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                  const SizedBox(height: 18),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Flexible(
                        child: Text(
                          'New here? ',
                          overflow: TextOverflow.ellipsis,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textColorSecondary,
                          ),
                        ),
                      ),
                      Flexible(
                        child: GestureDetector(
                          onTap: _isSubmitting
                              ? null
                              : () {
                                  _cancelGoogleSpinner();
                                  widget.onOpenSignUp?.call();
                                },
                          child: const Text(
                            'Create account',
                            overflow: TextOverflow.ellipsis,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFFD96B27),
                            ),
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

class _GoogleLogoBadge extends StatelessWidget {
  const _GoogleLogoBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: const Text(
        'G',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w800,
          color: Color(0xFF4285F4),
        ),
      ),
    );
  }
}
