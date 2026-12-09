import 'dart:io';

import 'package:aral_project/SharedComponents/app_snackbar.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

// ─────────────────────────────────────────────────────────────────────────
// STEP 5c: saves a file the SAME way the Reports page does, and then shows a
// small sheet from the bottom with two buttons:
//   OPEN  → opens the file in an app on the phone (PDF viewer, Excel...)
//   SHARE → the phone's share menu: WhatsApp, email, Drive, ...
//
//   Android → the app's own folder · other devices → documents folder
//   web     → a normal browser download
// The app's own folder is hard to find in the phone's file manager, so the
// SHARE button is the easy way to get the file OUT of the app.
// ─────────────────────────────────────────────────────────────────────────
class ImportFileSaver {
  const ImportFileSaver._();

  /// Saves [bytes] and returns the file path (null on web).
  static Future<String?> save({
    required String fileName,
    required Uint8List bytes,
    required MimeType mimeType,
  }) async {
    if (kIsWeb) {
      final dot = fileName.lastIndexOf('.');
      await FileSaver.instance.saveFile(
        name: fileName.substring(0, dot),
        bytes: bytes,
        ext: fileName.substring(dot + 1),
        mimeType: mimeType,
      );
      return null;
    }

    Directory? dir;
    if (Platform.isAndroid) dir = await getExternalStorageDirectory();
    dir ??= await getApplicationDocumentsDirectory();

    final file = File('${dir.path}${Platform.pathSeparator}$fileName');
    await file.writeAsBytes(bytes, flush: true);
    return file.path;
  }

  /// Shows the "file saved" sheet (name · Open · Share · Done).
  /// Same name as before, so the screens that call it do not change.
  static void notifySaved(BuildContext context, String fileName, String? path) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true, // the little grey bar on top of the sheet
      // colours and corners come from the theme's bottomSheetTheme
      builder: (_) => _SavedSheet(fileName: fileName, path: path),
    );
  }

  /// Shows the error in the app's error toast (white bar, red outline, dark
  /// text) and also prints it in the terminal, so we can see what went wrong.
  /// [stack] = where in the code it happened.
  static void notifyFailed(
    BuildContext context,
    Object error, [
    StackTrace? stack,
  ]) {
    // debugPrint writes to the terminal where `flutter run` is open.
    debugPrint('ARAL export failed: $error');
    if (stack != null) debugPrint(stack.toString());

    showAppSnackBar(
      context,
      'Could not create the file: $error',
      isError: true,
    );
  }
}

/// The content of the sheet.
class _SavedSheet extends StatelessWidget {
  const _SavedSheet({required this.fileName, required this.path});

  final String fileName;
  final String? path; // null on the web (the browser already downloaded it)

  /// The type of the file, so the other app knows what it receives.
  String get _mimeType => fileName.toLowerCase().endsWith('.pdf')
      ? 'application/pdf'
      : 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

  Future<void> _share(BuildContext context) async {
    try {
      // share_plus: opens the phone's own share menu with the file attached.
      await SharePlus.instance.share(
        ShareParams(files: [XFile(path!, mimeType: _mimeType)]),
      );
    } catch (e) {
      if (context.mounted) {
        showAppSnackBar(context, 'Could not share the file: $e', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool hasFile = path != null;
    final TextTheme text = Theme.of(context).textTheme;

    // SafeArea keeps the buttons above the phone's gesture bar.
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppTheme.spaceXl,
          0,
          AppTheme.spaceXl,
          AppTheme.spaceLg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min, // the sheet is only as tall as needed
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                // Same light-green circle as the other pages' success marks.
                Container(
                  width: AppTheme.badgeMd,
                  height: AppTheme.badgeMd,
                  decoration: const BoxDecoration(
                    color: AppTheme.secondaryContainer,
                    borderRadius: AppTheme.borderRadiusMd, // use borderRadiusSm for the small 24-px ones
                  ),
                  child: const Icon(
                    Icons.check_rounded,
                    color: AppTheme.primaryColor,
                  ),
                ),
                const SizedBox(width: AppTheme.spaceMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        fileName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleMedium,
                      ),
                      Text(
                        hasFile
                            ? 'Saved on this phone'
                            : 'Downloaded by your browser',
                        style: text.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (hasFile) ...[
              const SizedBox(height: AppTheme.spaceLg),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: AppTheme.controlHeight,
                      // The theme's green FilledButton (no manual colours).
                      child: FilledButton.icon(
                        onPressed: () => OpenFilex.open(path!),
                        icon: const Icon(
                          Icons.open_in_new_rounded,
                          size: AppTheme.iconMd,
                        ),
                        label: const Text('Open'),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTheme.spaceMd),
                  Expanded(
                    child: SizedBox(
                      height: AppTheme.controlHeight,
                      child: OutlinedButton.icon(
                        onPressed: () => _share(context),
                        icon: const Icon(
                          Icons.ios_share_rounded,
                          size: AppTheme.iconMd,
                        ),
                        label: const Text('Share'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: AppTheme.spaceSm),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}
