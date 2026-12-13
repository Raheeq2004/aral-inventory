import 'package:aral_project/Theme/theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'auth_banner.dart';
import 'auth_buttons.dart';

// The "Forgot password" dialog.
// (Split out of auth_widgets.dart, fix 4.6.)

// ─────────────────────────────────────────────────────────────────────────────
// Forgot password dialog
// ─────────────────────────────────────────────────────────────────────────────

/// Returns the email the reset link was sent to, or null if cancelled.
Future<String?> showForgotPasswordDialog(
  BuildContext context, {
  required String initialEmail,
  required Future<void> Function(String email) onSend,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) =>
        _ForgotPasswordDialog(initialEmail: initialEmail, onSend: onSend),
  );
}

class _ForgotPasswordDialog extends StatefulWidget {
  const _ForgotPasswordDialog({
    required this.initialEmail,
    required this.onSend,
  });

  final String initialEmail;
  final Future<void> Function(String email) onSend;

  @override
  State<_ForgotPasswordDialog> createState() => _ForgotPasswordDialogState();
}

class _ForgotPasswordDialogState extends State<_ForgotPasswordDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialEmail,
  );
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  bool _isSending = false;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSending || !_formKey.currentState!.validate()) return;

    setState(() {
      _isSending = true;
      _error = null;
    });

    final email = _controller.text.trim().toLowerCase();
    try {
      await widget.onSend(email);
      if (mounted) Navigator.of(context).pop(email);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = e.code == 'invalid-email'
            ? 'Please enter a valid email address.'
            : (e.message ?? 'Could not send reset link.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSending = false;
        _error = 'Something went wrong. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return AlertDialog(
      title: Row(
        children: [
          // Mint tile with the lock icon.
          Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: AppTheme.primaryContainer,
              borderRadius: AppTheme.borderRadiusSm,
            ),
            child: const Icon(
              Icons.lock_reset_rounded,
              color: AppTheme.onPrimaryContainer,
              size: AppTheme.iconMd,
            ),
          ),
          const SizedBox(width: AppTheme.spaceMd),
          Expanded(
            child: Text(
              'Reset password',
              style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              "Enter your account email and we'll send you a link to reset your password.",
              style: text.bodyMedium?.copyWith(
                color: AppTheme.textColorSecondary,
              ),
            ),
            const SizedBox(height: AppTheme.spaceLg),
            TextFormField(
              controller: _controller,
              keyboardType: TextInputType.emailAddress,
              autofocus: true,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _submit(),
              validator: (v) {
                final email = (v ?? '').trim();
                if (email.isEmpty) return 'Enter your email';
                if (!email.contains('@') || !email.contains('.')) {
                  return 'Enter a valid email address';
                }
                return null;
              },
              decoration: const InputDecoration(
                hintText: 'email@gmail.com',
                prefixIcon: Icon(Icons.email_outlined, size: AppTheme.iconMd),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: AppTheme.spaceMd),
              AuthBanner(
                data: AuthBannerData(
                  kind: AuthBannerKind.error,
                  message: _error!,
                ),
              ),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(
        AppTheme.spaceXl,
        0,
        AppTheme.spaceXl,
        AppTheme.spaceLg,
      ),
      actions: [
        TextButton(
          onPressed: _isSending ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isSending ? null : _submit,
          child: _isSending
              ? const AuthButtonSpinner()
              : const Text('Send reset link'),
        ),
      ],
    );
  }
}
