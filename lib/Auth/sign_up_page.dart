import 'dart:async';

import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class SignUpPage extends StatefulWidget {
  const SignUpPage({super.key, this.authService, this.onGoToLogin});

  final StaffAuthService? authService;
  final VoidCallback? onGoToLogin;

  @override
  State<SignUpPage> createState() => _SignUpPageState();
}

class _SignUpPageState extends State<SignUpPage> {
  late final StaffAuthService _auth = widget.authService ?? StaffAuthService();

  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _firstNameController = TextEditingController();
  final TextEditingController _middleNameController = TextEditingController();
  final TextEditingController _lastNameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;
  bool _obscurePassword = true;
  bool _isSubmitting = false;
  bool _isGoogleSubmitting = false;
  int _googleAttemptId = 0;
  bool _requestSent = false;
  String _submittedEmail = '';
  bool _emailAlreadyInUse = false;

  @override
  void initState() {
    super.initState();
    _emailController.addListener(() {
      if (_emailAlreadyInUse) {
        setState(() => _emailAlreadyInUse = false);
      }
    });
    _passwordController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _middleNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _cancelGoogleSpinner() {
    if (_isGoogleSubmitting) {
      _googleAttemptId++;
      setState(() => _isGoogleSubmitting = false);
    }
  }

  void _navigateBack() {
    if (_isSubmitting) return;
    _cancelGoogleSpinner();
    if (widget.onGoToLogin != null) {
      widget.onGoToLogin!();
    } else {
      Navigator.of(context).pop();
    }
  }

  int _passwordStrength(String password) {
    if (password.isEmpty) return 0;
    var score = 0;
    if (password.length >= 8) score++;
    if (RegExp(r'\d').hasMatch(password)) score++;
    if (RegExp(r'[A-Z]').hasMatch(password)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(password)) score++;
    return score.clamp(1, 4);
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    _cancelGoogleSpinner();

    setState(() {
      _autovalidateMode = AutovalidateMode.onUserInteraction;
      _emailAlreadyInUse = false;
    });

    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    final cleanEmail = _emailController.text.trim().toLowerCase();

    try {
      await _auth.registerPendingAccount(
        firstName: _firstNameController.text,
        middleName: _middleNameController.text,
        lastName: _lastNameController.text,
        email: cleanEmail,
        password: _passwordController.text,
      );
      if (!mounted) return;
      setState(() {
        _submittedEmail = cleanEmail;
        _requestSent = true;
      });
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      if (e.code == 'email-already-in-use') {
        setState(() => _emailAlreadyInUse = true);
        _formKey.currentState!.validate();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Could not create account.')),
        );
      }
    } on FirebaseException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e.message ?? 'Could not save user profile to database.',
          ),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not create account. Try again.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _signUpWithGoogle() async {
    if (_isGoogleSubmitting) return;

    final int attemptId = ++_googleAttemptId;
    setState(() => _isGoogleSubmitting = true);

    try {
      final result = await _auth.signInWithGoogle().timeout(
        const Duration(seconds: 5),
      );
      if (!mounted || attemptId != _googleAttemptId || result == null) return;

      if (result.status == StaffAccountStatus.approved) {
        return;
      } else if (result.status == StaffAccountStatus.rejected) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Access for ${result.email} was declined. Contact your admin.',
            ),
          ),
        );
      } else {
        setState(() {
          _submittedEmail = result.email;
          _requestSent = true;
        });
      }
    } on TimeoutException {
      if (!mounted || attemptId != _googleAttemptId) return;
    } on FirebaseAuthException catch (e) {
      if (!mounted || attemptId != _googleAttemptId) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message ?? 'Google sign-up failed.')),
      );
    } catch (_) {
      if (!mounted || attemptId != _googleAttemptId) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not sign up with Google. Try again.'),
        ),
      );
    } finally {
      if (mounted && attemptId == _googleAttemptId) {
        setState(() => _isGoogleSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_requestSent) {
      return _RequestSentView(
        email: _submittedEmail,
        onGoToLogin: () {
          if (widget.onGoToLogin != null) {
            widget.onGoToLogin!();
          } else {
            Navigator.of(context).pop();
          }
        },
      );
    }

    final strength = _passwordStrength(_passwordController.text);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                autovalidateMode: _autovalidateMode,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: _isSubmitting
                                        ? null
                                        : _navigateBack,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    visualDensity: VisualDensity.compact,
                                    icon: const Icon(
                                      Icons.arrow_back,
                                      color: AppTheme.secondaryColor,
                                      size: 25,
                                    ),
                                  ),
                                  const SizedBox(width: 10),

                                  const Flexible(
                                    child: Text(
                                      'Create account',
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 24,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textColorPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'Join ARAL as a stock keeper and start managing the inventory.',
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
                    const SizedBox(height: 20),

                    SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: (_isSubmitting || _isGoogleSubmitting)
                            ? null
                            : _signUpWithGoogle,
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
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    width: 22,
                                    height: 22,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    child: const Text(
                                      'G',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF4285F4),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  const Text(
                                    'Sign up with Google',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    Row(
                      children: [
                        Expanded(child: Divider(color: AppTheme.borderColor)),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 10),
                          child: Text(
                            'OR WITH EMAIL',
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
                    const SizedBox(height: 18),

                    const Text(
                      'Your Name',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: Color(0xFFD96B27),
                      ),
                    ),
                    const SizedBox(height: 10),

                    _LabeledField(
                      label: 'First name',
                      controller: _firstNameController,
                      hintText: 'Enter your first name',
                      hintStyle: const TextStyle(color: Colors.grey),
                      prefixIcon: Icons.person_outline,
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter your first name'
                          : null,
                    ),
                    const SizedBox(height: 12),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _LabeledField(
                            label: 'Middle name',
                            controller: _middleNameController,
                            hintText: 'Middle name',
                            hintStyle: const TextStyle(color: Colors.grey),
                            prefixIcon: Icons.person_outline,
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Enter your middle name'
                                : null,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _LabeledField(
                            label: 'Last name',
                            controller: _lastNameController,
                            hintText: 'Last name',
                            hintStyle: const TextStyle(color: Colors.grey),
                            prefixIcon: Icons.person_outline,
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Enter your last name'
                                : null,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    const Text(
                      'Your Account',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: Color(0xFFD96B27),
                      ),
                    ),
                    const SizedBox(height: 10),

                    _LabeledField(
                      label: 'Email',
                      controller: _emailController,
                      hintText: 'Enter your email address',
                      hintStyle: const TextStyle(color: Colors.grey),
                      prefixIcon: Icons.email_outlined,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      validator: (v) {
                        final email = (v ?? '').trim();
                        if (email.isEmpty) return 'Enter your email';
                        if (!email.contains('@') || !email.contains('.')) {
                          return 'Enter a valid email address';
                        }
                        if (_emailAlreadyInUse) {
                          return 'This email is already registered.';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 12),

                    const Text(
                      'Password',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.textColorPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,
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
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      validator: (v) {
                        final pwd = v ?? '';
                        if (pwd.length < 8 || !RegExp(r'\d').hasMatch(pwd)) {
                          return 'At least 8 characters, with a number';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: List.generate(4, (index) {
                        final active = index < strength;
                        final barColor = strength <= 1
                            ? Colors.red
                            : strength == 2
                            ? Colors.orange
                            : Colors.green;
                        return Expanded(
                          child: Container(
                            height: 4,
                            margin: EdgeInsets.only(right: index < 3 ? 4 : 0),
                            decoration: BoxDecoration(
                              color: active
                                  ? barColor
                                  : const Color(0xFFE5E7EB),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'At least 8 characters, with a number',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppTheme.textColorSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),

                    _LabeledField(
                      label: 'Confirm password',
                      controller: _confirmPasswordController,
                      hintText: '••••••••',
                      hintStyle: const TextStyle(color: Colors.grey),
                      prefixIcon: Icons.lock_outline,
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      validator: (v) {
                        if (v != _passwordController.text) {
                          return "Passwords don't match";
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 22),

                    SizedBox(
                      height: 48,
                      child: ElevatedButton(
                        onPressed: _isSubmitting ? null : _submit,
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
                            : const Text('Create account'),
                      ),
                    ),
                    const SizedBox(height: 14),

                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text(
                          'Already have an account? ',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textColorSecondary,
                          ),
                        ),
                        GestureDetector(
                          onTap: _isSubmitting ? null : _navigateBack,
                          child: const Text(
                            'Log in',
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
      ),
    );
  }
}

class _RequestSentView extends StatelessWidget {
  const _RequestSentView({required this.email, required this.onGoToLogin});

  final String email;
  final VoidCallback onGoToLogin;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: const Color(0xFFD96B27),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.crop_free,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Request sent',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textColorPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your admin needs to approve $email before you can start scanning.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.textColorSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppTheme.borderColor),
                    ),
                    child: const Column(
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.check_circle,
                              color: Colors.green,
                              size: 18,
                            ),
                            SizedBox(width: 10),
                            Text('Account created'),
                          ],
                        ),
                        SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              Icons.schedule,
                              color: Color(0xFFD96B27),
                              size: 18,
                            ),
                            SizedBox(width: 10),
                            Text('Waiting for admin approval'),
                          ],
                        ),
                        SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(
                              Icons.qr_code_scanner,
                              color: Colors.grey,
                              size: 18,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'Start scanning',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 48,
                    child: ElevatedButton(
                      onPressed: onGoToLogin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF162B49),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Go to log in'),
                    ),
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

class _LabeledField extends StatelessWidget {
  const _LabeledField({
    required this.label,
    required this.controller,
    required this.hintText,
    required this.prefixIcon,
    this.hintStyle,
    this.keyboardType,
    this.obscureText = false,
    this.textInputAction,
    this.onFieldSubmitted,
    this.validator,
  });

  final String label;
  final TextEditingController controller;
  final String hintText;
  final IconData prefixIcon;
  final TextStyle? hintStyle;
  final TextInputType? keyboardType;
  final bool obscureText;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onFieldSubmitted;
  final FormFieldValidator<String>? validator;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppTheme.textColorPrimary,
          ),
        ),
        const SizedBox(height: 6),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          obscureText: obscureText,
          textInputAction: textInputAction,
          onFieldSubmitted: onFieldSubmitted,
          validator: validator,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: hintStyle,
            prefixIcon: Icon(prefixIcon, size: 18),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.red),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: const BorderSide(color: Colors.red, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }
}
