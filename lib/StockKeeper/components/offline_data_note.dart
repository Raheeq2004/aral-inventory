import 'package:aral_project/StockKeeper/models/scan_labels.dart';
import 'package:aral_project/StockKeeper/providers/offline_catalog.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

/// A small yellow line on the scan pages (Steps 1 and 2), shown ONLY when
/// the phone is offline:
///   "Offline · using data saved today 10:42"
///   "Offline · no data saved on this phone yet. Connect once to download it."
///
/// So the keeper knows the scanner still works, and how old its data is.
/// Yellow = "careful / waiting", the same meaning as the OfflineBanner and
/// the Pending chip; the TEXT is dark so it is easy to read.
///
/// ValueListenableBuilder: rebuilds this line every time
/// ConnectivityService.instance.isOnline changes (a `ValueNotifier<bool>`),
/// so it appears / disappears by itself when Wi-Fi goes off / on.
class OfflineDataNote extends StatelessWidget {
  const OfflineDataNote({super.key});

  @override
  Widget build(BuildContext context) {
    // read (not watch): the catalog isn't a ChangeNotifier; we only need its
    // current values each time the online state changes.
    final catalog = context.read<OfflineCatalog>();

    return ValueListenableBuilder<bool>(
      valueListenable: ConnectivityService.instance.isOnline,
      builder: (context, online, _) {
        if (online) return const SizedBox.shrink(); // online → nothing

        final text = catalog.isReady
            ? 'Offline · using item data from ${savedAtText(catalog.savedAt)}'
            : 'Offline · no data saved on this phone yet. '
                  'Connect once to download it.';

        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: AppTheme.spaceMd),
          padding: const EdgeInsets.symmetric(
            horizontal: AppTheme.spaceMd,
            vertical: AppTheme.spaceSm,
          ),
          decoration: BoxDecoration(
            color: AppTheme.warningContainer,
            border: Border.all(
              color: AppTheme.warningBorder,
              width: AppTheme.borderMedium,
            ),
            borderRadius: AppTheme.borderRadiusMd,
          ),
          child: Row(
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: AppTheme.iconMd,
                color: AppTheme.warningColor,
              ),
              const SizedBox(width: AppTheme.spaceSm),
              // Expanded → long text wraps instead of overflowing
              Expanded(
                child: Text(
                  text,
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: AppTheme.textColorPrimary),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
