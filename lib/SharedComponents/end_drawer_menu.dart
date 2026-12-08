import 'package:aral_project/Auth/staff_auth_service.dart';
import 'package:aral_project/SharedComponents/app_snackbar.dart';
import 'package:aral_project/StockKeeper/PendingSyncPage/pending_sync_page.dart';
import 'package:aral_project/StockKeeper/providers/pending_sync_provider.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// The side menu (burger icon). ONE widget for both roles:
//
//   WORKER (isAdmin: false)          ADMIN (isAdmin: true)
//   ───────────────────────          ──────────────────────
//   header: name + "Stock keeper"    header: name + "Administrator"
//   Pending sync                     Import items
//   ─────────────                    ─────────────
//   Change password                  Change password
//   [ Log out ]                      [ Log out ]
//
// "Pending sync" is only for workers: it counts the scans waiting on THIS
// phone, and an admin does not scan. "Import items" is only for the admin.
//
// DESIGN (v3):
//   • the panel is plain white (the theme's drawer tint is switched off);
//   • the header is the one "brand moment" (dark-green gradient), compact;
//   • every row looks the same: light-green icon square · title · arrow.
//     No subtitles and no section captions, so nothing is uneven;
//   • Log out is a red-outline button pinned at the bottom, away from the
//     other rows, so it is hard to tap by accident.
// No colours are written in this file: they all come from AppTheme.
// ─────────────────────────────────────────────────────────────────────────
class EndDrawerMenu extends StatelessWidget {
  const EndDrawerMenu({
    super.key,
    this.authService,
    this.isAdmin = false,
    this.onOpenImport,
  });

  final StaffAuthService? authService;

  /// true → the admin version of the menu (see the table above).
  final bool isAdmin;

  /// What the "Import items" row does. AdminRouting gives it, so this shared
  /// file does not need to know the Admin pages. null → the row is hidden.
  final VoidCallback? onOpenImport;

  // ───────────────────────── actions ─────────────────────────

  void _openImport(BuildContext context) {
    Navigator.of(context).pop(); // close the drawer first
    onOpenImport!();
  }

  void _openPendingSync(BuildContext context) {
    final navigator = Navigator.of(context);
    navigator.pop(); // close the drawer first
    navigator.push(MaterialPageRoute(builder: (_) => const PendingSyncPage()));
  }

  void _openChangePassword(BuildContext context, StaffAuthService auth) {
    final rootContext = Navigator.of(context, rootNavigator: true).context;
    Navigator.of(context).pop(); // close the drawer first
    showDialog<void>(
      context: rootContext,
      builder: (_) => _ChangePasswordDialog(auth: auth),
    );
  }

  Future<void> _logOut(BuildContext context, StaffAuthService auth) async {
    // Everything below is taken BEFORE the first `await`: afterwards the
    // drawer (and its context) may already be gone.
    final rootNavigator = Navigator.of(context, rootNavigator: true);
    final drawerNavigator = Navigator.of(context);
    final rootContext = rootNavigator.context;

    if (drawerNavigator.canPop()) drawerNavigator.pop();

    try {
      await auth.signOut();
      rootNavigator.popUntil((route) => route.isFirst);
    } catch (_) {
      // The toast is shown after an `await`, so first check the screen is
      // still there.
      if (rootContext.mounted) {
        showAppSnackBar(
          rootContext,
          'Could not log out. Try again.',
          isError: true,
        );
      }
    }
  }

  // ───────────────────────── the menu ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final auth =
        authService ?? Provider.of<StaffAuthService>(context, listen: false);

    // The name was saved on the account when the user signed up
    // (updateDisplayName). An account made by hand in the Firebase console
    // may have none, so we fall back to the role's name.
    final savedName = (auth.currentUser?.displayName ?? '').trim();
    final shownName = savedName.isNotEmpty
        ? savedName
        : (isAdmin ? 'Admin' : 'Stock keeper');

    return Drawer(
      // Plain white: without these two lines Material 3 tints the drawer
      // grey-green.
      backgroundColor: AppTheme.surfaceColor,
      surfaceTintColor: Colors.transparent,
      // NOTE: no SafeArea around everything. The gradient header must reach
      // the very top of the screen (behind the status bar), so the header
      // adds the top gap itself, and only the Log out button is wrapped in a
      // SafeArea at the bottom.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _DrawerHeader(name: shownName, isAdmin: isAdmin),

          // Expanded + ListView: the rows scroll if a small phone is short
          // of room, and "Log out" stays pinned at the bottom.
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppTheme.spaceMd),
              children: [
                // ── group 1: what this role does in the app ──
                if (isAdmin && onOpenImport != null)
                  _MenuRow(
                    icon: Icons.table_chart_outlined,
                    title: 'Import items',
                    onTap: () => _openImport(context),
                  ),
                if (!isAdmin)
                  _MenuRow(
                    icon: Icons.sync_rounded,
                    title: 'Pending sync',
                    // Number of transactions still waiting on this phone.
                    // `Builder` gives a small context of its own, so only
                    // this badge redraws when the number changes.
                    badge: Builder(
                      builder: (context) {
                        final n = context
                            .watch<PendingSyncProvider>()
                            .waitingCount;
                        // Yellow = "waiting", the same meaning as everywhere.
                        return n == 0
                            ? const SizedBox.shrink()
                            : Badge.count(
                                count: n,
                                backgroundColor: AppTheme.warningBorder,
                                textColor: AppTheme.textColorPrimary,
                              );
                      },
                    ),
                    onTap: () => _openPendingSync(context),
                  ),

                // a thin line between the two groups (replaces the captions)
                const Divider(height: AppTheme.spaceLg),

                // ── group 2: the account ──
                _MenuRow(
                  icon: Icons.lock_reset_rounded,
                  title: 'Change password',
                  onTap: () => _openChangePassword(context, auth),
                ),
              ],
            ),
          ),

          // Log out: pinned at the bottom, under a thin line.
          DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppTheme.borderColor)),
            ),
            // SafeArea(top: false) = keep the button above the phone's
            // bottom gesture bar, but do not add a gap at the top.
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppTheme.spaceLg,
                  AppTheme.spaceMd,
                  AppTheme.spaceLg,
                  AppTheme.spaceLg,
                ),
                child: SizedBox(
                  height: AppTheme.controlHeight,
                  // Red outline + red icon + red word: it is a "leave"
                  // action, so it is the only red thing in the menu.
                  child: OutlinedButton.icon(
                    onPressed: () => _logOut(context, auth),
                    icon: const Icon(
                      Icons.logout_rounded,
                      size: AppTheme.iconMd,
                    ),
                    label: const Text('Log out'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppTheme.errorColor,
                      side: const BorderSide(
                        color: AppTheme.errorColor,
                        width: AppTheme.borderMedium,
                      ),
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

/// One row of the menu: light-green icon square · title · (badge) · arrow.
/// All rows share this widget, so they always have the same height and look.
class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;

  /// Optional small widget before the arrow (the "Pending sync" count).
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: AppTheme.borderRadiusMd, // the ripple follows the corners
      onTap: onTap,
      child: SizedBox(
        height: AppTheme.controlHeight + AppTheme.spaceSm, // 56
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppTheme.spaceSm),
          child: Row(
            children: [
              // The same light-green icon square as on the other pages.
              Container(
                width: AppTheme.iconLg + AppTheme.spaceMd, // 36
                height: AppTheme.iconLg + AppTheme.spaceMd,
                decoration: const BoxDecoration(
                  color: AppTheme.secondaryContainer,
                  borderRadius: AppTheme.borderRadiusMd,
                ),
                child: Icon(
                  icon,
                  size: AppTheme.iconMd,
                  color: AppTheme.primaryColor,
                ),
              ),
              const SizedBox(width: AppTheme.spaceMd),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (badge != null) ...[
                badge!,
                const SizedBox(width: AppTheme.spaceSm),
              ],
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.textColorSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Top of the menu (AURORA): a pale mint gradient, a round white avatar with
/// the first letter, the name, and a small white chip with the role.
class _DrawerHeader extends StatelessWidget {
  const _DrawerHeader({required this.name, required this.isAdmin});

  final String name;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return Container(
      // The gradient lives in the theme (tintGradient): the palest green,
      // diagonal. A thin line under it separates it from the menu rows.
      decoration: const BoxDecoration(
        gradient: AppTheme.tintGradient,
        border: Border(bottom: BorderSide(color: AppTheme.green100)),
      ),
      // `MediaQuery.paddingOf(context).top` = height of the status bar, so
      // the content starts BELOW it while the gradient fills behind it.
      padding: EdgeInsets.fromLTRB(
        AppTheme.spaceLg,
        MediaQuery.paddingOf(context).top + AppTheme.spaceLg,
        AppTheme.spaceLg,
        AppTheme.spaceLg,
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: AppTheme.badgeMd / 2,
            backgroundColor: AppTheme.surfaceColor,
            // The letter's colour (dark green).
            foregroundColor: AppTheme.onSecondaryContainer,
            child: Text(
              String.fromCharCode(name.runes.first)
                  .toUpperCase(), // first letter
              style: text.titleLarge,
            ),
          ),
          const SizedBox(width: AppTheme.spaceMd),
          // Expanded: a long name ends with "..." instead of overflowing.
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.titleLarge,
                ),
                const SizedBox(height: AppTheme.spaceXs),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppTheme.spaceMd,
                    vertical: AppTheme.spaceXs / 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceColor,
                    borderRadius: AppTheme.borderRadiusFull,
                    border: Border.all(color: AppTheme.primaryColor),
                  ),
                  child: Text(
                    isAdmin ? 'Administrator' : 'Stock keeper',
                    style: text.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppTheme.primaryColor,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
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
      final rootContext = Navigator.of(context, rootNavigator: true).context;
      Navigator.of(context).pop();
      showAppSnackBar(rootContext, 'You are not signed in.', isError: true);
      return;
    }

    setState(() {
      _isSaving = true;
      _errorText = null;
    });

    try {
      await user.updatePassword(newPassword);
      if (!mounted) return;
      // Take the root context BEFORE closing the dialog: the dialog's own
      // context is gone once it is popped.
      final rootContext = Navigator.of(context, rootNavigator: true).context;
      Navigator.of(context).pop();
      if (rootContext.mounted) {
        showAppSnackBar(
          rootContext,
          'Password updated successfully',
          isSuccess: true,
        );
      }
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
    final TextTheme text = Theme.of(context).textTheme;
    final pwd = _passwordController.text;
    final strength = _passwordStrength(pwd);
    final hasMinLength = pwd.length >= 8;
    final hasNumber = RegExp(r'\d').hasMatch(pwd);
    final bool rulesMet = hasMinLength && hasNumber;

    // Strength colours follow the app's meaning:
    //   weak / fair  → yellow  ("needs attention")
    //   good / strong → forest green ("good")
    // Red is NOT used: a weak password is not an error yet.
    final Color barColor = strength <= 2
        ? AppTheme.warningBorder
        : AppTheme.successColor;

    final strengthLabel = switch (strength) {
      0 => 'At least 8 characters, with a number',
      1 => 'Weak — add more characters or a number',
      2 => 'Fair — add uppercase or a symbol to strengthen',
      3 => 'Good password',
      _ => 'Strong password',
    };

    // No shape / colour here: the Dialog takes white + radius 12 from the
    // theme (dialogTheme in theme.dart).
    return Dialog(
      insetPadding: const EdgeInsets.symmetric(
        horizontal: AppTheme.spaceXl - 4,
        vertical: AppTheme.spaceXl,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppTheme.spaceXl - 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header: a mint square with a dark-green icon, title, hint.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: AppTheme.badgeMd,
                    height: AppTheme.badgeMd,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryContainer,
                      borderRadius: AppTheme.borderRadiusMd,
                    ),
                    child: const Icon(
                      Icons.lock_reset_rounded,
                      color: AppTheme.onPrimaryContainer,
                      size: AppTheme.iconLg,
                    ),
                  ),
                  const SizedBox(width: AppTheme.spaceMd),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Change password', style: text.titleLarge),
                        const SizedBox(height: AppTheme.spaceXs / 2),
                        Text(
                          'Choose a strong password to keep your account secure.',
                          style: text.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.spaceLg + 2),

              // ERROR message: white box, red outline, red icon, DARK text.
              if (_errorText != null) ...[
                Container(
                  padding: const EdgeInsets.all(AppTheme.spaceMd),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceColor,
                    borderRadius: AppTheme.borderRadiusSm,
                    border: Border.all(
                      color: AppTheme.errorColor,
                      width: AppTheme.borderMedium,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: AppTheme.errorColor,
                        size: AppTheme.iconMd,
                      ),
                      const SizedBox(width: AppTheme.spaceSm),
                      Expanded(
                        child: Text(
                          _errorText!,
                          style: text.bodyMedium?.copyWith(
                            color: AppTheme.textColorPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppTheme.spaceMd + 2),
              ],

              Text('New password', style: text.labelLarge),
              const SizedBox(height: AppTheme.spaceSm - 2),
              // The field's look (border, fill, green focus ring) comes from
              // inputDecorationTheme in theme.dart. Here we only add the
              // hint, the icons.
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
                  prefixIcon: const Icon(
                    Icons.lock_outline_rounded,
                    size: AppTheme.iconMd,
                  ),
                  suffixIcon: IconButton(
                    tooltip: _obscureNewPassword
                        ? 'Show password'
                        : 'Hide password',
                    icon: Icon(
                      _obscureNewPassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: AppTheme.iconMd,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscureNewPassword = !_obscureNewPassword;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.spaceSm),

              // 4-dash password strength bar underneath the first field
              Row(
                children: List.generate(4, (index) {
                  final active = index < strength;
                  return Expanded(
                    child: AnimatedContainer(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : AppTheme.durBase,
                      height: AppTheme.spaceXs,
                      margin: EdgeInsets.only(
                        right: index < 3 ? AppTheme.spaceXs + 1 : 0,
                      ),
                      decoration: BoxDecoration(
                        color: active ? barColor : AppTheme.borderColor,
                        borderRadius: AppTheme.borderRadiusFull,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(height: AppTheme.spaceSm - 2),
              Row(
                children: [
                  Icon(
                    rulesMet
                        ? Icons.check_circle_rounded
                        : Icons.info_outline_rounded,
                    size: AppTheme.iconSm,
                    color: rulesMet
                        ? AppTheme.successColor
                        : AppTheme.textColorSecondary,
                  ),
                  const SizedBox(width: AppTheme.spaceSm - 2),
                  Expanded(
                    child: Text(
                      strengthLabel,
                      style: text.bodySmall?.copyWith(
                        color: rulesMet
                            ? AppTheme.successColor
                            : AppTheme.textColorSecondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTheme.spaceMd + 2),

              Text('Confirm new password', style: text.labelLarge),
              const SizedBox(height: AppTheme.spaceSm - 2),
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
                  hintText: '••••••••',
                  prefixIcon: const Icon(
                    Icons.lock_outline_rounded,
                    size: AppTheme.iconMd,
                  ),
                  suffixIcon: IconButton(
                    tooltip: _obscureConfirmPassword
                        ? 'Show password'
                        : 'Hide password',
                    icon: Icon(
                      _obscureConfirmPassword
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: AppTheme.iconMd,
                    ),
                    onPressed: () {
                      setState(() {
                        _obscureConfirmPassword = !_obscureConfirmPassword;
                      });
                    },
                  ),
                ),
              ),
              const SizedBox(height: AppTheme.spaceXl - 2),

              // Buttons: NO style here. Outlined = Cancel, Elevated = Save;
              // both get their look (and 48 px height) from the theme.
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.of(context).pop(),
                      child: const Text('Cancel'),
                    ),
                  ),
                  const SizedBox(width: AppTheme.spaceMd),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isSaving ? null : _savePassword,
                      child: _isSaving
                          ? const SizedBox(
                              width: AppTheme.iconMd,
                              height: AppTheme.iconMd,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppTheme.textColorPrimary,
                              ),
                            )
                          : const Text('Save'),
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