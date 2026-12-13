import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

import 'auth_buttons.dart';
import 'auth_common.dart';
import 'auth_form.dart';
import 'auth_header.dart';

// The "Request sent" page shown after sign-up.
// (Split out of auth_widgets.dart, fix 4.6.)

// ─────────────────────────────────────────────────────────────────────────────
// "Request sent" view (shown after sign-up)
// Same look as the form page: dark header on top, light sheet below.
// ─────────────────────────────────────────────────────────────────────────────

class AuthRequestSentView extends StatefulWidget {
  const AuthRequestSentView({
    super.key,
    required this.email,
    required this.onGoToLogin,
  });

  final String email;
  final VoidCallback onGoToLogin;

  @override
  State<AuthRequestSentView> createState() => _AuthRequestSentViewState();
}

class _AuthRequestSentViewState extends State<AuthRequestSentView>
    with SingleTickerProviderStateMixin {
  // Its own opening: the header parts, then the card, then the button.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: AuthTiming.timeline.duration,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1.0;
    } else {
      _intro.forward();
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    return CustomScrollView(
      physics: const ClampingScrollPhysics(),
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AuthHeader(
                title: 'Request sent',
                subtitle: 'Waiting for your admin.',
                intro: _intro,
              ),
              Expanded(
                child: AuthBody(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AuthReveal(
                        intro: _intro,
                        startMs: AuthTiming.switcher,
                        child: Text(
                          'Your admin needs to approve ${widget.email} before you can start scanning.',
                          textAlign: TextAlign.center,
                          style: text.bodyMedium?.copyWith(
                            color: AppTheme.textColorSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.spaceXl),
                      AuthReveal(
                        intro: _intro,
                        startMs: AuthTiming.fields,
                        child: Container(
                          padding: const EdgeInsets.all(AppTheme.spaceLg),
                          decoration: BoxDecoration(
                            color: AppTheme.surfaceColor,
                            borderRadius: AppTheme.borderRadiusMd,
                            border: Border.all(color: AppTheme.borderColor),
                          ),
                          child: const Column(
                            children: [
                              _StatusRow(
                                icon: Icons.check_circle_rounded,
                                color: AppTheme.successColor,
                                text: 'Account created',
                              ),
                              SizedBox(height: AppTheme.spaceMd),
                              _StatusRow(
                                icon: Icons.schedule_rounded,
                                color: AppTheme.warningColor,
                                text: 'Waiting for admin approval',
                                bold: true,
                              ),
                              SizedBox(height: AppTheme.spaceMd),
                              _StatusRow(
                                icon: Icons.qr_code_scanner_rounded,
                                color: AppTheme.textColorSecondary,
                                text: 'Start scanning',
                                muted: true,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: AppTheme.spaceXl),
                      AuthReveal(
                        intro: _intro,
                        startMs: AuthTiming.actions,
                        child: AuthPrimaryButton(
                          label: 'Go to log in',
                          onPressed: widget.onGoToLogin,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({
    required this.icon,
    required this.color,
    required this.text,
    this.muted = false,
    this.bold = false,
  });

  final IconData icon;
  final Color color;
  final String text;
  final bool muted;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: AppTheme.iconMd),
        const SizedBox(width: AppTheme.spaceMd - 2),
        Text(
          text,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: bold ? FontWeight.w700 : null,
            color: muted
                ? AppTheme.textColorSecondary
                : AppTheme.textColorPrimary,
          ),
        ),
      ],
    );
  }
}
