import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/StockKeeper/PendingSyncPage/pending_sync_page.dart';
import 'package:aral_project/StockKeeper/providers/pending_sync_provider.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class EndDrawerMenu extends StatelessWidget {
  const EndDrawerMenu({super.key, this.authService});

  final StaffAuthService? authService;

  @override
  Widget build(BuildContext context) {
    final auth =
        authService ?? Provider.of<StaffAuthService>(context, listen: false);

    return Drawer(
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
              child: Text(
                'Account',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
            ),
            const Divider(height: 1),

            ListTile(
              leading: const Icon(Icons.sync_rounded),
              title: const Text('Pending sync'),
              // number of transactions still waiting on this phone
              trailing: Builder(
                builder: (context) {
                  final n = context.watch<PendingSyncProvider>().waitingCount;
                  return n == 0
                      ? const SizedBox.shrink()
                      : Badge.count(count: n);
                },
              ),
              onTap: () {
                final navigator = Navigator.of(context);
                navigator.pop(); // close the drawer first
                navigator.push(
                  MaterialPageRoute(builder: (_) => const PendingSyncPage()),
                );
              },
            ),
            ListTile(
              hoverColor: const Color(0xFFFDE6D2).withValues(alpha: 0.7),
              splashColor: const Color(0xFFFDE6D2),
              leading: const Icon(Icons.lock_reset_rounded),
              title: const Text('Change password'),
              onTap: () {
                final rootContext = Navigator.of(
                  context,
                  rootNavigator: true,
                ).context;
                Navigator.of(context).pop(); // Close the drawer first
                showDialog<void>(
                  context: rootContext,
                  builder: (_) => _ChangePasswordDialog(auth: auth),
                );
              },
            ),
            const Spacer(),
            const Divider(height: 1),
            ListTile(
              hoverColor: Colors.red.withValues(alpha: 0.08),
              splashColor: Colors.red.withValues(alpha: 0.15),
              leading: const Icon(Icons.logout_rounded, color: Colors.red),
              title: const Text(
                'Log out',
                style: TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onTap: () async {
                final rootNavigator = Navigator.of(
                  context,
                  rootNavigator: true,
                );
                final drawerNavigator = Navigator.of(context);
                final scaffoldMessenger = ScaffoldMessenger.of(
                  rootNavigator.context,
                );

                if (drawerNavigator.canPop()) {
                  drawerNavigator.pop();
                }

                try {
                  await auth.signOut();
                  rootNavigator.popUntil((route) => route.isFirst);
                } catch (_) {
                  scaffoldMessenger.showSnackBar(
                    const SnackBar(
                      content: Text('Could not log out. Try again.'),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog({required this.auth});

  final StaffAuthService auth;

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmController = TextEditingController();

  bool _obscureNewPassword = true;
  bool _obscureConfirmPassword = true;
  bool _isSaving = false;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    _passwordController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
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

  Future<void> _savePassword() async {
    if (_isSaving) return;

    final newPassword = _passwordController.text;
    final confirmPassword = _confirmController.text;

    if (newPassword.length < 8 || !RegExp(r'\d').hasMatch(newPassword)) {
      setState(() {
        _errorText = 'Use at least 8 characters, including a number.';
      });
      return;
    }

    if (newPassword != confirmPassword) {
      setState(() {
        _errorText = "Passwords don't match.";
      });
      return;
    }

    final user = widget.auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('You are not signed in.')));
      return;
    }

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    try {
      await user.updatePassword(newPassword);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(
        Navigator.of(context, rootNavigator: true).context,
      );
      Navigator.of(context).pop();
      messenger.showSnackBar(
        const SnackBar(content: Text('Password updated successfully')),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorText = e.code == 'requires-recent-login'
            ? 'Please log out and log in again before changing your password.'
            : (e.message ?? 'Could not update password.');
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorText = 'Could not update password. Try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pwd = _passwordController.text;
    final strength = _passwordStrength(pwd);
    final hasMinLength = pwd.length >= 8;
    final hasNumber = RegExp(r'\d').hasMatch(pwd);

    final barColor = strength <= 1
        ? Colors.red
        : strength == 2
        ? Colors.orange
        : Colors.green;

    final strengthLabel = switch (strength) {
      0 => 'At least 8 characters, with a number',
      1 => 'Weak — add more characters or a number',
      2 => 'Fair — add uppercase or a symbol to strengthen',
      3 => 'Good password',
      _ => 'Strong password',
    };

    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header matching Login / SignUp branding
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFFD96B27),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.lock_reset_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Change password',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.textColorPrimary,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Choose a strong password to keep your account secure.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.textColorSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              if (_errorText != null) ...[
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDF2F2),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade300),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _errorText!,
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: Color(0xFF991B1B),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
              ],

              const Text(
                'New password',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textColorPrimary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _passwordController,
                obscureText: _obscureNewPassword,
                autofocus: true,
                enabled: !_isSaving,
                textInputAction: TextInputAction.next,
                onChanged: (_) {
                  if (_errorText != null) {
                    setState(() => _errorText = null);
                  }
                },
                decoration: InputDecoration(
                  hintText: '••••••••',
                  hintStyle: TextStyle(color: Colors.grey),
                  prefixIcon: const Icon(Icons.lock_outline, size: 18),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                      width: 1.5,
                      color: Color(0xFFD96B27),
                    ),
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureNewPassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscureNewPassword = !_obscureNewPassword;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // 4-dash password strength bar underneath the first field
              Row(
                children: List.generate(4, (index) {
                  final active = index < strength;
                  return Expanded(
                    child: Container(
                      height: 4,
                      margin: EdgeInsets.only(right: index < 3 ? 5 : 0),
                      decoration: BoxDecoration(
                        color: active ? barColor : const Color(0xFFE5E7EB),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    (hasMinLength && hasNumber)
                        ? Icons.check_circle_rounded
                        : Icons.info_outline_rounded,
                    size: 14,
                    color: (hasMinLength && hasNumber)
                        ? Colors.green
                        : AppTheme.textColorSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      strengthLabel,
                      style: TextStyle(
                        fontSize: 12,
                        color: (hasMinLength && hasNumber)
                            ? Colors.green.shade700
                            : AppTheme.textColorSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              const Text(
                'Confirm new password',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textColorPrimary,
                ),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _confirmController,
                obscureText: _obscureConfirmPassword,
                enabled: !_isSaving,
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_errorText != null) {
                    setState(() => _errorText = null);
                  }
                },
                onSubmitted: (_) => _savePassword(),
                decoration: InputDecoration(
                  hintStyle: TextStyle(color: Colors.grey),
                  hintText: '••••••••',
                  prefixIcon: const Icon(Icons.lock_outline, size: 18),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 14,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppTheme.borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: const BorderSide(
                      width: 1.5,
                      color: Color(0xFFD96B27),
                    ),
                  ),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureConfirmPassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 18,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscureConfirmPassword = !_obscureConfirmPassword;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: 22),

              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: OutlinedButton(
                        onPressed: _isSaving
                            ? null
                            : () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.textColorPrimary,
                          side: BorderSide(color: AppTheme.borderColor),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: ElevatedButton(
                        onPressed: _isSaving ? null : _savePassword,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF162B49),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: _isSaving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('Save'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
