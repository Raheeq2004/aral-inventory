import 'dart:async';

import 'package:aral_project/Auth/auth_widgets.dart';
import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

/// One page for both "Log in" and "Sign up".
///
/// Shared fields (email, password) are the same widgets and controllers in
/// both modes. Sign-up-only parts (name fields, strength bar, confirm
/// password) animate in/out and are removed from the tree when hidden.
class AuthPage extends StatefulWidget {
  const AuthPage({
    super.key,
    required this.authService,
    required this.onApprovedLogin,
    this.initialMode = AuthMode.login,
  });

  final StaffAuthService authService;
  final VoidCallback onApprovedLogin;
  final AuthMode initialMode;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage>
    with SingleTickerProviderStateMixin {
  StaffAuthService get _auth => widget.authService;

  // 0 = login, 1 = sign up. One controller drives the wave, the tab colors
  // and the show/hide of the sign-up-only fields, so they always stay in sync.
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 560),
    value: widget.initialMode == AuthMode.signUp ? 1 : 0,
  );
  late final Animation<double> _progress = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOutCubic,
  );

  // Shared controllers (kept across mode switches).
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  // Sign-up only.
  final _firstCtrl = TextEditingController();
  final _middleCtrl = TextEditingController();
  final _lastCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();

  // A fresh key on every mode switch clears old validation errors
  // while the controllers keep the typed text.
  GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  AutovalidateMode _autovalidate = AutovalidateMode.disabled;

  late AuthMode _mode = widget.initialMode;
  bool _isSubmitting = false;
  bool _isGoogleSubmitting = false;
  int _googleAttemptId = 0;

  bool _credentialError = false;
  bool _emailInUse = false;
  AuthBannerData? _banner;

  bool _requestSent = false;
  String _submittedEmail = '';

  bool get _isLogin => _mode == AuthMode.login;

  @override
  void initState() {
    super.initState();
    _emailCtrl.addListener(() {
      if (_emailInUse) setState(() => _emailInUse = false);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _firstCtrl.dispose();
    _middleCtrl.dispose();
    _lastCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  // ── State helpers ──────────────────────────────────────────────────────────

  void _clearFeedback() {
    _credentialError = false;
    _emailInUse = false;
    _banner = null;
  }

  void _cancelGoogleSpinner() {
    if (_isGoogleSubmitting) {
      _googleAttemptId++;
      setState(() => _isGoogleSubmitting = false);
    }
  }

  void _switchMode(AuthMode next) {
    if (next == _mode || _isSubmitting) return;
    FocusScope.of(context).unfocus();
    _cancelGoogleSpinner();

    setState(() {
      _mode = next;
      _formKey = GlobalKey<FormState>();
      _autovalidate = AutovalidateMode.disabled;
      _clearFeedback();
      _passwordCtrl.clear();
      _confirmCtrl.clear();
    });

    _controller.animateTo(next == AuthMode.signUp ? 1 : 0);
  }

  void _goToLoginFromRequestSent() {
    setState(() {
      _requestSent = false;
      _mode = AuthMode.login;
      _formKey = GlobalKey<FormState>();
      _autovalidate = AutovalidateMode.disabled;
      _clearFeedback();
      _passwordCtrl.clear();
      _confirmCtrl.clear();
    });
    _controller.value = 0;
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ── Results shared by email and Google flows ───────────────────────────────

  void _handleSessionResult(StaffSessionResult result) {
    if (result.status == StaffAccountStatus.approved) {
      widget.onApprovedLogin();
      return;
    }

    if (result.status == StaffAccountStatus.rejected) {
      setState(() {
        _clearFeedback();
        _banner = AuthBannerData(
          kind: AuthBannerKind.error,
          title: 'Account not approved',
          message:
              'Your request for ${result.email} was declined. Contact your admin for help.',
        );
      });
      return;
    }

    // Pending approval.
    if (!_isLogin) {
      setState(() {
        _submittedEmail = result.email;
        _requestSent = true;
      });
      return;
    }

    setState(() {
      _clearFeedback();
      _banner = AuthBannerData(
        kind: AuthBannerKind.warning,
        title: result.isNewUser
            ? 'Request sent for approval'
            : 'Waiting for approval',
        message: result.isNewUser
            ? 'Your account for ${result.email} was created. Your admin must approve it before you can log in.'
            : "Your admin hasn't approved ${result.email} yet. Try again later.",
      );
    });
  }

  // ── Submit ─────────────────────────────────────────────────────────────────

  Future<void> _submit() => _isLogin ? _login() : _signUp();

  Future<void> _login() async {
    if (_isSubmitting) return;
    _cancelGoogleSpinner();

    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;

    if (email.isEmpty || password.isEmpty) {
      setState(() {
        _clearFeedback();
        _setCredentialError();
      });
      return;
    }

    setState(() {
      _isSubmitting = true;
      _clearFeedback();
    });

    try {
      final result = await _auth.signInWithEmail(
        email: email,
        password: password,
      );
      if (!mounted) return;
      _handleSessionResult(result);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _clearFeedback();
        _setCredentialError();
      });
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Red fields + one generic message (doesn't reveal which one is wrong).
  void _setCredentialError() {
    _credentialError = true;
    _banner = const AuthBannerData(
      kind: AuthBannerKind.error,
      message: 'Wrong email or password. Check them and try again.',
    );
  }

  Future<void> _signUp() async {
    if (_isSubmitting) return;
    _cancelGoogleSpinner();

    setState(() {
      _autovalidate = AutovalidateMode.onUserInteraction;
      _emailInUse = false;
    });
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);
    final email = _emailCtrl.text.trim().toLowerCase();

    try {
      await _auth.registerPendingAccount(
        firstName: _firstCtrl.text,
        middleName: _middleCtrl.text,
        lastName: _lastCtrl.text,
        email: email,
        password: _passwordCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _submittedEmail = email;
        _requestSent = true;
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'email-already-in-use') {
        setState(() => _emailInUse = true);
        _formKey.currentState?.validate();
      } else {
        _showSnack(e.message ?? 'Could not create account.');
      }
    } on FirebaseException catch (e) {
      if (!mounted) return;
      _showSnack(e.message ?? 'Could not save user profile to database.');
    } catch (_) {
      if (!mounted) return;
      _showSnack('Could not create account. Try again.');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _google() async {
    if (_isGoogleSubmitting) return;

    final attempt = ++_googleAttemptId;
    setState(() {
      _isGoogleSubmitting = true;
      _clearFeedback();
    });

    try {
      final result = await _auth.signInWithGoogle().timeout(
        const Duration(seconds: 5),
      );
      if (!mounted || attempt != _googleAttemptId || result == null) return;
      _handleSessionResult(result);
    } on TimeoutException {
      // Spinner is cleared in finally; a late approved session is still
      // picked up by RoleAuthGate through the auth stream.
    } on FirebaseAuthException catch (e) {
      if (!mounted || attempt != _googleAttemptId) return;
      _showSnack(e.message ?? 'Google sign-in failed.');
    } catch (_) {
      if (!mounted || attempt != _googleAttemptId) return;
      _showSnack('Could not continue with Google. Try again.');
    } finally {
      if (mounted && attempt == _googleAttemptId) {
        setState(() => _isGoogleSubmitting = false);
      }
    }
  }

  Future<void> _openForgotPassword() async {
    final sentTo = await showForgotPasswordDialog(
      context,
      initialEmail: _emailCtrl.text.trim(),
      onSend: _auth.sendPasswordResetEmail,
    );
    if (sentTo == null || !mounted) return;

    setState(() {
      _clearFeedback();
      _banner = AuthBannerData(
        kind: AuthBannerKind.success,
        title: 'Password reset email sent',
        message:
            'If an account exists for $sentTo, check your inbox (and spam folder) for reset instructions.',
      );
    });
  }

  // ── Validators (sign-up only; login is checked in _login) ──────────────────

  FormFieldValidator<String>? _required(String message) {
    if (_isLogin) return null;
    return (v) => (v == null || v.trim().isEmpty) ? message : null;
  }

  String? _validateEmail(String? v) {
    if (_isLogin) return null;
    final email = (v ?? '').trim();
    if (email.isEmpty) return 'Enter your email';
    if (!email.contains('@') || !email.contains('.')) {
      return 'Enter a valid email address';
    }
    if (_emailInUse) return 'This email is already registered.';
    return null;
  }

  String? _validatePassword(String? v) {
    if (_isLogin) return null;
    final pwd = v ?? '';
    if (pwd.length < 8 || !RegExp(r'\d').hasMatch(pwd)) {
      return 'At least 8 characters, with a number';
    }
    return null;
  }

  String? _validateConfirm(String? v) {
    if (_isLogin) return null;
    return v != _passwordCtrl.text ? "Passwords don't match" : null;
  }

  // ── UI ─────────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        layoutBuilder: (current, previous) => Stack(
          fit: StackFit.passthrough,
          children: [...previous, if (current != null) current],
        ),
        child: _requestSent
            ? AuthRequestSentView(
                key: const ValueKey('sent'),
                email: _submittedEmail,
                onGoToLogin: _goToLoginFromRequestSent,
              )
            : _buildForm(),
      ),
    );
  }

  Widget _buildForm() {
    final busy = _isSubmitting;

    return SingleChildScrollView(
      key: const ValueKey('form'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AuthHeader(
            mode: _mode,
            progress: _progress,
            onModeSelected: _switchMode,
          ),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AuthLayout.maxWidth),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                  child: Form(
                    key: _formKey,
                    autovalidateMode: _autovalidate,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        AuthBannerSlot(data: _banner),

                        // Sign-up only: name fields + "Your account" label.
                        AuthCollapsible(
                          animation: _progress,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const AuthSectionLabel('Your name'),
                              const SizedBox(height: 10),
                              AuthField(
                                label: 'First name',
                                controller: _firstCtrl,
                                hint: 'Enter your first name',
                                icon: Icons.person_outline,
                                textInputAction: TextInputAction.next,
                                validator: _required('Enter your first name'),
                              ),
                              const SizedBox(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: AuthField(
                                      label: 'Middle name',
                                      controller: _middleCtrl,
                                      hint: 'Middle name',
                                      icon: Icons.person_outline,
                                      textInputAction: TextInputAction.next,
                                      validator: _required(
                                        'Enter your middle name',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: AuthField(
                                      label: 'Last name',
                                      controller: _lastCtrl,
                                      hint: 'Last name',
                                      icon: Icons.person_outline,
                                      textInputAction: TextInputAction.next,
                                      validator: _required(
                                        'Enter your last name',
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 18),
                              const AuthSectionLabel('Your account'),
                              const SizedBox(height: 10),
                            ],
                          ),
                        ),

                        // Shared fields.
                        AuthField(
                          label: 'Email',
                          controller: _emailCtrl,
                          hint: 'Enter your email address',
                          icon: Icons.email_outlined,
                          hasError: _credentialError,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          validator: _validateEmail,
                        ),
                        const SizedBox(height: 12),
                        AuthField(
                          label: 'Password',
                          controller: _passwordCtrl,
                          hint: _isLogin
                              ? 'Enter your password'
                              : 'Create a password',
                          icon: Icons.lock_outline,
                          isPassword: true,
                          hasError: _credentialError,
                          textInputAction: _isLogin
                              ? TextInputAction.done
                              : TextInputAction.next,
                          onSubmitted: _isLogin ? (_) => _submit() : null,
                          validator: _validatePassword,
                          labelTrailing: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 180),
                            child: _isLogin
                                ? AuthTextLink(
                                    key: const ValueKey('forgot'),
                                    text: 'Forgot password?',
                                    onTap: busy ? null : _openForgotPassword,
                                  )
                                : const SizedBox.shrink(
                                    key: ValueKey('no-forgot'),
                                  ),
                          ),
                        ),

                        // Sign-up only: strength bar + confirm password.
                        AuthCollapsible(
                          animation: _progress,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SizedBox(height: 8),
                              AuthPasswordStrength(controller: _passwordCtrl),
                              const SizedBox(height: 12),
                              AuthField(
                                label: 'Confirm password',
                                controller: _confirmCtrl,
                                hint: 'Re-enter your password',
                                icon: Icons.lock_outline,
                                isPassword: true,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _submit(),
                                validator: _validateConfirm,
                              ),
                            ],
                          ),
                        ),

                        const SizedBox(height: 20),
                        AuthPrimaryButton(
                          label: _isLogin ? 'Log in' : 'Create account',
                          showArrow: true,
                          loading: busy,
                          onPressed: _submit,
                        ),
                        const SizedBox(height: 16),
                        const AuthDivider(),
                        const SizedBox(height: 16),
                        AuthGoogleButton(
                          label: _isLogin
                              ? 'Continue with Google'
                              : 'Sign up with Google',
                          loading: _isGoogleSubmitting,
                          onPressed: (busy || _isGoogleSubmitting)
                              ? null
                              : _google,
                        ),
                        const SizedBox(height: 16),
                        AuthFooterLink(
                          prompt: _isLogin
                              ? 'New here?'
                              : 'Already have an account?',
                          action: _isLogin ? 'Create account' : 'Log in',
                          onTap: busy
                              ? null
                              : () => _switchMode(
                                  _isLogin ? AuthMode.signUp : AuthMode.login,
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
