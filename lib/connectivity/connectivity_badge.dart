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
    // The same badge for both states, only the colour, icon and word change:
    //   Online  → GREEN outline + soft green fill + cloud-done icon
    //   Offline → RED outline   + soft red fill   + cloud-off icon
    // Same border width, same padding (as StatusChip) → it keeps its size.
    // (Colour is never the only clue: the word and the icon change too.)
    final bool online = _isOnline;
    final Color ink = online ? AppTheme.successColor : AppTheme.errorColor;
    final Color fill = online
        ? AppTheme.successContainer
        : AppTheme.errorContainer;

    // `disableAnimationsOf` = true when the phone's "reduce motion" is on.
    final Duration fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppTheme.durBase;

    return Semantics(
      label: online ? 'Online' : 'Offline',
      excludeSemantics: true,
      // AnimatedContainer = glides between the green and red outline.
      child: AnimatedContainer(
        duration: fade,
        curve: AppTheme.easeEnter,
        padding: const EdgeInsets.symmetric(
          horizontal: AppTheme.spaceMd,
          vertical: AppTheme.spaceXs + 1,
        ),
        decoration: BoxDecoration(
          color: fill,
          borderRadius: AppTheme.borderRadiusSm,
          border: Border.all(color: ink, width: AppTheme.borderMedium),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // AnimatedSwitcher = the old icon fades out, the new one fades in.
            // The ValueKey tells it the icon really changed.
            AnimatedSwitcher(
              duration: fade,
              child: Icon(
                online ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
                key: ValueKey(online),
                size: AppTheme.iconSm,
                color: ink,
              ),
            ),
            const SizedBox(width: AppTheme.spaceSm),
            Text(
              online ? 'Online' : 'Offline',
              style: Theme.of(context).textTheme.labelLarge
                  ?.copyWith(color: AppTheme.textColorPrimary),
            ),
          ],
        ),
      ),
    );
  }
}
