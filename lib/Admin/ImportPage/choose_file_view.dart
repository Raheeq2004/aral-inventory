import 'package:aral_project/Admin/ImportPage/import_file_saver.dart';
import 'package:aral_project/Admin/ImportPage/import_files.dart';
import 'package:aral_project/Admin/ImportPage/import_provider.dart';
import 'package:aral_project/Admin/ImportPage/import_widgets.dart';
import 'package:aral_project/Theme/theme.dart';
import 'package:aral_project/connectivity/connectivity_service.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

// ─────────────────────────────────────────────────────────────────────────
// STEP 4b: screen 1 of the Import page — choose the Excel file.
// (The button "Check file" is in the page's bottom bar.)
// ─────────────────────────────────────────────────────────────────────────
class ChooseFileView extends StatefulWidget {
  const ChooseFileView({super.key});

  @override
  State<ChooseFileView> createState() => _ChooseFileViewState();
}

class _ChooseFileViewState extends State<ChooseFileView> {
  // A TextEditingController reads / controls what is typed in a TextField.
  // We create it here and MUST dispose it (below) to free its memory.
  final _fromId = TextEditingController();
  final _toId = TextEditingController();

  @override
  void dispose() {
    _fromId.dispose();
    _toId.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    // `read` (not `watch`): we only CALL a method here, we don't need to
    // redraw when the provider changes. Taken BEFORE `await` because the
    // screen could be gone when the picker comes back.
    final provider = context.read<ImportProvider>();

    // file_picker 13: ask for ONE file, only .xlsx. Returns null when the
    // admin cancels.
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
    );
    if (file == null) return;

    final bytes = await file.readAsBytes(); // the whole file in memory
    await provider.loadFile(file.name, bytes);
  }

  /// Saves the empty template (just the column names) like any other export.
  Future<void> _downloadTemplate() async {
    const name = 'ARAL_items_template.xlsx';
    try {
      final path = await ImportFileSaver.save(
        fileName: name,
        bytes: ImportFiles.template(),
        mimeType: MimeType.microsoftExcel,
      );
      if (!mounted) return; // the screen may be gone after the await
      ImportFileSaver.notifySaved(context, name, path);
    } catch (e) {
      if (mounted) ImportFileSaver.notifyFailed(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    // `watch` → this screen redraws whenever the provider calls
    // notifyListeners().
    final p = context.watch<ImportProvider>();

    // Column = the title is PINNED on top (it never scrolls under the
    // stepper), and the list takes all the room that is left (Expanded).
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add new items from Excel',
                style: TextStyle(
                  fontSize: 22,
                  height: 28 / 22,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textColorPrimary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'We check every row first. Nothing is saved until you confirm.',
                style: TextStyle(
                  fontSize: 14,
                  height: 20 / 14,
                  color: AppTheme.textColorSecondary,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
            children: [
              // Offline banner. ValueListenableBuilder redraws only this part
              // when the phone goes online/offline.
              ValueListenableBuilder<bool>(
                valueListenable: ConnectivityService.instance.isOnline,
                builder: (context, online, _) {
                  if (online) return const SizedBox.shrink(); // draws nothing
                  return const Padding(
                    padding: EdgeInsets.only(bottom: 14),
                    child: ImportBanner(
                      kind: ImportBannerKind.warning,
                      icon: Icons.wifi_off_rounded,
                      text: "You're offline. Importing needs the internet, so connect first.",
                    ),
                  );
                },
              ),

              // A message from the provider (unreadable file, missing column...).
              if (p.error != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: ImportBanner(kind: ImportBannerKind.error, text: p.error!),
                ),

              // Upload box (no file yet), a spinner while a big file is opened,
              // or the chosen file.
              if (p.hasFile)
                _fileCard(p)
              else if (p.reading)
                const _ReadingCard()
              else
                _uploadBox(),
              const SizedBox(height: 14),

              _columnsCard(),
              const SizedBox(height: 14),

              _reprintCard(p),
            ],
          ),
        ),
      ],
    );
  }

  /// The big dashed box: tap → file picker.
  Widget _uploadBox() {
    return DashedBorderBox(
      color: AppTheme.secondaryColor,
      child: Material(
        // Material + InkWell = the tap ripple, clipped to the rounded corners.
        color: AppTheme.surfaceColor,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: _pickFile,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: const BoxDecoration(
                      color: AppTheme.secondaryContainer,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.table_chart_outlined,
                      size: 28,
                      color: AppTheme.onSecondaryContainer,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Choose Excel file',
                    style: TextStyle(
                      fontSize: 17,
                      height: 22 / 17,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textColorPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '.xlsx only · the first row holds the column names',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      height: 18 / 13,
                      color: AppTheme.textColorSecondary,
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

  /// The file that was chosen: name, rows found, and an ✕ to remove it.
  Widget _fileCard(ImportProvider p) {
    return ImportCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppTheme.successContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.table_chart_outlined,
              color: AppTheme.onSuccessContainer,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.fileName ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis, // long names end with "..."
                  style: const TextStyle(
                    fontSize: 15,
                    height: 20 / 15,
                    fontWeight: FontWeight.w500,
                    color: AppTheme.textColorPrimary,
                  ),
                ),
                Text(
                  '${p.fileRowCount} rows found · ready to check',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 18 / 13,
                    color: AppTheme.textColorSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Remove file',
            onPressed: p.removeFile,
            icon: const Icon(
              Icons.close_rounded,
              color: AppTheme.textColorSecondary,
            ),
          ),
        ],
      ),
    );
  }

  /// "Your sheet needs these columns" + required / optional chips.
  Widget _columnsCard() {
    const optional = ['COLOR', 'UOM Code', 'SW', 'Stock'];

    return ImportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your sheet needs these columns',
            style: TextStyle(
              fontSize: 15,
              height: 20 / 15,
              fontWeight: FontWeight.w500,
              color: AppTheme.textColorPrimary,
            ),
          ),
          const SizedBox(height: 12),
          // Wrap = a row that continues on the next line when it is full.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              const ImportChip(
                text: 'Item Code *',
                background: AppTheme.primaryContainer,
                foreground: AppTheme.onPrimaryContainer,
                bold: true,
              ),
              const ImportChip(
                text: 'Length *',
                background: AppTheme.primaryContainer,
                foreground: AppTheme.onPrimaryContainer,
                bold: true,
              ),
              for (final name in optional)
                ImportChip(
                  text: name,
                  background: AppTheme.surfaceColor,
                  foreground: AppTheme.textColorPrimary,
                  bordered: true,
                ),
            ],
          ),
          const SizedBox(height: 12),
          const Text(
            '* Required. Length is in metres. An empty Stock is saved as 0.',
            style: TextStyle(
              fontSize: 13,
              height: 18 / 13,
              color: AppTheme.textColorSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _downloadTemplate,
              icon: const Icon(Icons.download_rounded, size: 18),
              label: const Text('Download empty template'),
              style: TextButton.styleFrom(
                foregroundColor: AppTheme.primaryColor,
                padding: EdgeInsets.zero, // lines up with the text above
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// "Reprint labels": a range of ids → label preview.
  Widget _reprintCard(ImportProvider p) {
    return ImportCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Reprint labels',
            style: TextStyle(
              fontSize: 15,
              height: 20 / 15,
              fontWeight: FontWeight.w500,
              color: AppTheme.textColorPrimary,
            ),
          ),
          const Text(
            'For items already in the system. Enter a range of IDs.',
            style: TextStyle(
              fontSize: 13,
              height: 18 / 13,
              color: AppTheme.textColorSecondary,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _idField(_fromId, 'From ID')),
              const SizedBox(width: 10),
              Expanded(child: _idField(_toId, 'To ID')),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: OutlinedButton.icon(
              // onPressed: null → the button is greyed out and does nothing.
              onPressed: p.busy
                  ? null
                  : () {
                      FocusScope.of(context).unfocus(); // close the keyboard
                      p.previewReprint(
                        int.tryParse(_fromId.text.trim()),
                        int.tryParse(_toId.text.trim()),
                      );
                    },
              icon: const Icon(Icons.qr_code_2_rounded, size: 18),
              label: const Text('Preview labels'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppTheme.primaryColor,
                side: const BorderSide(color: AppTheme.primaryColor),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _idField(TextEditingController controller, String label) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number, // number keyboard
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );
  }
}

/// Shown for a moment while a big Excel file is being read.
class _ReadingCard extends StatelessWidget {
  const _ReadingCard();

  @override
  Widget build(BuildContext context) {
    return const ImportCard(
      padding: EdgeInsets.all(20),
      child: Row(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
          SizedBox(width: 14),
          Expanded(
            child: Text(
              'Reading the file…',
              style: TextStyle(fontSize: 15, color: AppTheme.textColorPrimary),
            ),
          ),
        ],
      ),
    );
  }
}