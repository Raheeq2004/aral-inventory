import 'dart:io';

import 'package:aral_project/Theme/theme.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// STEP 5c: saves a file the SAME way the Reports page does, and shows the
// same pop-up: "<file> saved   OPEN".
//   Android → the app's own folder · other devices → documents folder
//   web     → a normal browser download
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
  /// Shows the pop-up: the file name, "saved", and an OPEN button.
  static void notifySaved(BuildContext context, String fileName, String? path) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppTheme.textColorPrimary,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          duration: const Duration(seconds: 6),
          content: Text(
            '$fileName saved',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white),
          ),
          action: path == null
              ? null
              : SnackBarAction(
                  label: 'OPEN',
                  textColor: AppTheme.primaryContainer,
                  onPressed: () => OpenFilex.open(path),
                ),
        ),
      );
  }

  static void notifyFailed(BuildContext context, Object error) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppTheme.errorColor,
          content: Text(
            'Could not create the file: $error',
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
  }
}