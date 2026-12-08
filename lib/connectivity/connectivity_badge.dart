import 'dart:async';

import 'package:aral_project/Theme/theme.dart';
import 'package:flutter/material.dart';

import 'connectivity_service.dart';

class ConnectivityBadge extends StatefulWidget {
  const ConnectivityBadge({super.key});

  @override
  State<ConnectivityBadge> createState() => _ConnectivityBadgeState();
}

class _ConnectivityBadgeState extends State<ConnectivityBadge> {
  final ConnectivityService _connectivityService = ConnectivityService.instance;
  bool _isOnline = true;
  StreamSubscription<bool>? _connectivitySubscription;

  @override
  void initState() {
    super.initState();
    _isOnline = _connectivityService.isOnline.value;
    unawaited(_initConnection());

    _connectivitySubscription = _connectivityService.onConnectivityChanged
        .listen((bool isOnline) {
          if (mounted) {
            setState(() {
              _isOnline = isOnline;
            });
          }
        });
  }

  Future<void> _initConnection() async {
    final bool initialStatus = await _connectivityService
        .checkInitialConnection();
    if (mounted) {
      setState(() {
        _isOnline = initialStatus;
      });
    }
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Online → calm: white pill, thin grey outline, dark text, a small dot.
    // Offline → something is wrong: RED outline + a cloud-off icon.
    // (Colour is never the only clue: the word and the icon change too.)
    final bool online = _isOnline;

    // `disableAnimationsOf` = true when the phone's "reduce motion" is on.
    final Duration fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppTheme.durBase;

    return Semantics(
      label: online ? 'Online' : 'Offline',
      excludeSemantics: true,
      // AnimatedContainer = a Container that glides between two looks
      // (here: the outline colour/width) instead of jumping.
      child: AnimatedContainer(
        duration: fade,
        curve: AppTheme.easeEnter,
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spaceMd,
          vertical: AppTheme.spaceSm - 1,
        ),
        decoration: BoxDecoration(
          color: AppTheme.surfaceColor,
          borderRadius: AppTheme.borderRadiusFull,
          border: Border.all(
            color: online ? AppTheme.outlineColor : AppTheme.errorColor,
            width: online ? AppTheme.borderThin : AppTheme.borderMedium,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (online)
              Container(
                width: AppTheme.spaceSm,
                height: AppTheme.spaceSm,
                // AURORA: the "online" dot is the bright logo green.
                decoration: const BoxDecoration(
                  color: AppTheme.accentColor,
                  shape: BoxShape.circle,
                ),
              )
            else
              const Icon(
                Icons.cloud_off_rounded,
                size: AppTheme.iconSm,
                color: AppTheme.errorColor,
              ),
            const SizedBox(width: AppTheme.spaceSm),
            Text(
              online ? 'Online' : 'Offline',
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: AppTheme.textColorPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}