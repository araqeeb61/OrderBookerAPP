import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../data/repository.dart';
import '../data/seed_data.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/toast_helper.dart';

class BackupImportScreen extends StatefulWidget {
  final List<Product> products;
  final List<SaleRecord> sales;
  final BusinessSettings settings;
  final DatabaseMeta meta;
  final Future<RestoreResult> Function(BackupPayload payload, String mode) onRestoreBackup;
  final Future<ImportResult> Function(List<ParsedProductImportRow> rows, bool updateExisting)
      onImportProducts;
  final Future<void> Function() onClearAll;
  final Future<void> Function() onLoadSamples;
  final Future<void> Function() onBackupCompleted;

  const BackupImportScreen({
    super.key,
    required this.products,
    required this.sales,
    required this.settings,
    required this.meta,
    required this.onRestoreBackup,
    required this.onImportProducts,
    required this.onClearAll,
    required this.onLoadSamples,
    required this.onBackupCompleted,
  });

  @override
  State<BackupImportScreen> createState() => _BackupImportScreenState();
}

class _BackupImportScreenState extends State<BackupImportScreen> {
  final _importCtrl = TextEditingController();

  BackupPayload? _pendingBackup;
  String _restoreMode = 'merge';
  String? _backupError;
  bool _restoring = false;

  List<ParsedProductImportRow>? _parsedRows;
  bool _updateExisting = false;
  String? _importError;
  bool _importing = false;

  bool _confirmClear = false;

  @override
  void dispose() {
    _importCtrl.dispose();
    super.dispose();
  }

  Future<void> _downloadFullBackup() async {
    try {
      final payload = await LedgerRepository.exportBackupPayload();
      final jsonText = const JsonEncoder.withIndent('  ').convert(payload.toJson());
      final stamp = DateTime.now().toIso8601String().substring(0, 10);
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/ledgerflow-backup-$stamp.json');
      await file.writeAsString(jsonText, flush: true);
      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/json')],
        subject: 'LedgerFlow Backup ($stamp)',
      );
      await widget.onBackupCompleted();
      if (mounted) showAppToast(context, 'Full business backup exported.');
    } catch (_) {
      if (mounted) showAppToast(context, 'Could not export backup.', isError: true);
    }
  }

  Future<void> _pickBackupFile() async {
    setState(() {
      _backupError = null;
      _pendingBackup = null;
    });
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (result == null || result.files.isEmpty) return;
      final path = result.files.single.path;
      if (path == null) return;
      final text = await File(path).readAsString();
      final validated = LedgerRepository.validateBackupJson(text);
      if (mounted) setState(() => _pendingBackup = validated);
    } catch (e) {
      if (mounted) {
        setState(() => _backupError = e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> _applyRestore() async {
    final payload = _pendingBackup;
    if (payload == null) return;
    setState(() => _restoring = true);
    try {
      final res = await widget.onRestoreBackup(payload, _restoreMode);
      if (mounted) {
        setState(() => _pendingBackup = null);
        showAppToast(
          context,
          _restoreMode == 'replace'
              ? 'Backup restored (${res.productsCount} products, ${res.salesCount} sales).'
              : 'Merged ${res.productsCount} new products and ${res.salesCount} new sales.',
        );
      }
    } catch (e) {
      if (mounted) {
        showAppToast(context, e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    } finally {
      if (mounted) setState(() => _restoring = false);
    }
  }

  void _runParse(String text) {
    setState(() => _importError = null);
    if (text.trim().isEmpty) {
      setState(() => _parsedRows = null);
      return;
    }
    try {
      final rows = LedgerRepository.parseProductImportText(text);
      if (rows.isEmpty) {
        setState(() {
          _importError = 'No product rows found.';
          _parsedRows = null;
        });
      } else {
        setState(() => _parsedRows = rows);
      }
    } catch (e) {
      setState(() {
        _importError = e.toString().replaceFirst('Exception: ', '');
        _parsedRows = null;
      });
    }
  }

  Future<void> _pickImportFile() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'json', 'txt'],
      );
      if (result == null || result.files.isEmpty) return;
      final path = result.files.single.path;
      if (path == null) return;
      final text = await File(path).readAsString();
      _importCtrl.text = text;
      _runParse(text);
    } catch (e) {
      if (mounted) {
        setState(() => _importError = e.toString().replaceFirst('Exception: ', ''));
      }
    }
  }

  Future<void> _shareCsv(String content, String filename, String toastMsg) async {
    try {
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/$filename');
      await file.writeAsString(content, flush: true);
      await Share.shareXFiles([XFile(file.path, mimeType: 'text/csv')]);
      if (mounted) showAppToast(context, toastMsg);
    } catch (_) {
      if (mounted) showAppToast(context, 'Could not export CSV.', isError: true);
    }
  }

  Future<void> _commitImport() async {
    final rows = _parsedRows;
    if (rows == null) return;
    setState(() => _importing = true);
    try {
      final res = await widget.onImportProducts(rows, _updateExisting);
      if (mounted) {
        _importCtrl.clear();
        setState(() => _parsedRows = null);
        showAppToast(
          context,
          'Imported: ${res.added} added, ${res.updated} updated, ${res.skipped} skipped.',
        );
      }
    } catch (e) {
      if (mounted) {
        showAppToast(context, e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cur = widget.settings.currencySymbol;
    final validCount = _parsedRows?.where((r) => r.error == null).length ?? 0;
    final errorCount = _parsedRows?.where((r) => r.error != null).length ?? 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      children: [
        Text(
          'Backup & Import',
          style: AppTypography.display(
            size: 26,
            weight: FontWeight.w700,
            color: context.textPrimary,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Keep offline backups of your entire database and import products via CSV or JSON.',
          style: AppTypography.sans(size: 13.5, color: context.textMuted),
        ),
        const SizedBox(height: 18),

        // Full Business Backup
        _card(
          context,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.backup_outlined, color: context.primaryAccent, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Full Business Backup (JSON)',
                      style: AppTypography.display(
                        size: 17,
                        weight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${widget.products.length} products · ${widget.sales.length} sales · Last backup: ${widget.meta.lastBackupAt != null ? formatDateTime(widget.meta.lastBackupAt!) : 'Not backed up yet'}',
                style: AppTypography.sans(size: 13, color: context.textMuted),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _downloadFullBackup,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 44),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: const Text('Export Backup'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _pickBackupFile,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 44),
                      side: BorderSide(color: context.borderStrongColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.upload_file_outlined, size: 18),
                    label: const Text('Restore File'),
                  ),
                ],
              ),
              if (_backupError != null) ...[
                const SizedBox(height: 12),
                _errorBanner(context, _backupError!),
              ],
              if (_pendingBackup != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.bgColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: context.borderStrongColor),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Backup ready to restore',
                                    style: AppTypography.sans(
                                        size: 14,
                                        weight: FontWeight.w700,
                                        color: context.textPrimary)),
                                Text(
                                  '${_pendingBackup!.products.length} products · ${_pendingBackup!.sales.length} sales',
                                  style: AppTypography.sans(
                                      size: 12, color: context.textMuted),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() => _pendingBackup = null),
                            child: const Text('Cancel'),
                          ),
                        ],
                      ),
                      RadioListTile<String>(
                        value: 'merge',
                        groupValue: _restoreMode,
                        onChanged: (v) => setState(() => _restoreMode = v!),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeColor: AppColors.primary,
                        title: const Text('Merge with current data'),
                      ),
                      RadioListTile<String>(
                        value: 'replace',
                        groupValue: _restoreMode,
                        onChanged: (v) => setState(() => _restoreMode = v!),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        activeColor: AppColors.primary,
                        title: const Text('Replace everything'),
                      ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _restoring ? null : _applyRestore,
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 42),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text(_restoring ? 'Restoring...' : 'Apply Restore'),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Product CSV / JSON Import
        _card(
          context,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(Icons.table_chart_outlined, color: context.primaryAccent, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Import Products (CSV or JSON)',
                      style: AppTypography.display(
                        size: 17,
                        weight: FontWeight.w700,
                        color: context.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Columns: name, price, productCode (auto-generated if blank), category, stock, notes.',
                style: AppTypography.sans(size: 12.5, color: context.textMuted),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => _shareCsv(
                      kSampleProductsCsv,
                      'sample-products-template.csv',
                      'Sample CSV ready.',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      side: BorderSide(color: context.borderStrongColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Sample CSV'),
                  ),
                  FilledButton.icon(
                    onPressed: _pickImportFile,
                    style: FilledButton.styleFrom(
                      backgroundColor: context.isDark ? Colors.white : AppColors.lightText,
                      foregroundColor: context.isDark ? AppColors.lightText : Colors.white,
                      minimumSize: const Size(0, 40),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.upload_outlined, size: 16),
                    label: const Text('Upload CSV / JSON'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text('Or paste CSV / JSON rows directly',
                  style: AppTypography.sans(
                      size: 12, weight: FontWeight.w500, color: context.textSecondary)),
              const SizedBox(height: 6),
              TextField(
                controller: _importCtrl,
                maxLines: 4,
                onChanged: _runParse,
                style: AppTypography.mono(size: 11.5, color: context.textPrimary),
                decoration: const InputDecoration(hintText: kSampleProductsCsv),
              ),
              if (_importError != null) ...[
                const SizedBox(height: 12),
                _errorBanner(context, _importError!),
              ],
              if (_parsedRows != null && _parsedRows!.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$validCount valid',
                        style: AppTypography.sans(
                            size: 13.5,
                            weight: FontWeight.w700,
                            color: context.emeraldText),
                      ),
                      if (errorCount > 0) ...[
                        TextSpan(
                          text: ' · ',
                          style: TextStyle(color: context.textMuted),
                        ),
                        TextSpan(
                          text: '$errorCount invalid',
                          style: AppTypography.sans(
                              size: 13.5,
                              weight: FontWeight.w700,
                              color: context.redText),
                        ),
                      ],
                    ],
                  ),
                ),
                CheckboxListTile(
                  value: _updateExisting,
                  onChanged: (v) => setState(() => _updateExisting = v ?? false),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.primary,
                  title: const Text('Update existing product if code matches'),
                ),
                Container(
                  constraints: const BoxConstraints(maxHeight: 220),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.borderColor),
                  ),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: _parsedRows!.length > 50 ? 50 : _parsedRows!.length,
                    separatorBuilder: (_, __) => Divider(color: context.borderColor),
                    itemBuilder: (context, idx) {
                      final r = _parsedRows![idx];
                      return ListTile(
                        dense: true,
                        title: Text(
                          r.name.isNotEmpty ? r.name : '—',
                          style: AppTypography.sans(
                              size: 13, weight: FontWeight.w600, color: context.textPrimary),
                        ),
                        subtitle: Text(
                          'Row ${r.rowIndex} · ${r.productCode.isNotEmpty ? r.productCode : 'Auto'}',
                          style: AppTypography.mono(size: 11, color: context.textMuted),
                        ),
                        trailing: r.error != null
                            ? Text(r.error!,
                                style: AppTypography.sans(
                                    size: 11.5,
                                    weight: FontWeight.w600,
                                    color: context.redText))
                            : Text(
                                formatCurrency(r.originalPrice, cur),
                                style: AppTypography.mono(
                                    size: 12.5,
                                    weight: FontWeight.w700,
                                    color: context.emeraldText),
                              ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () {
                        _importCtrl.clear();
                        setState(() => _parsedRows = null);
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: context.borderStrongColor),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Clear'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: (validCount == 0 || _importing) ? null : _commitImport,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Text(
                        _importing ? 'Importing...' : 'Import $validCount Products',
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Spreadsheet Exports
        _card(
          context,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Spreadsheet Exports (CSV)',
                style: AppTypography.display(
                  size: 16,
                  weight: FontWeight.w700,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Open your products or complete sales history in Excel or Google Sheets.',
                style: AppTypography.sans(size: 12.5, color: context.textMuted),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  OutlinedButton(
                    onPressed: () => _shareCsv(
                      LedgerRepository.buildProductsCsv(widget.products),
                      'products-export.csv',
                      'Products CSV exported.',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      side: BorderSide(color: context.borderStrongColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Export Products CSV'),
                  ),
                  OutlinedButton(
                    onPressed: () => _shareCsv(
                      LedgerRepository.buildSalesCsv(widget.sales),
                      'sales-ledger-export.csv',
                      'Sales CSV exported.',
                    ),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      side: BorderSide(color: context.borderStrongColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Export Sales CSV'),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Local Data Management
        _card(
          context,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Local Data Management',
                style: AppTypography.display(
                  size: 16,
                  weight: FontWeight.w700,
                  color: context.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Start with a clean slate or reload demo records for testing.',
                style: AppTypography.sans(size: 12.5, color: context.textMuted),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: () async {
                      await widget.onLoadSamples();
                      if (mounted) {
                        showAppToast(context, 'Sample catalog and orders loaded.');
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      side: BorderSide(color: context.borderStrongColor),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text('Load Sample Data'),
                  ),
                  if (_confirmClear) ...[
                    TextButton(
                      onPressed: () => setState(() => _confirmClear = false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () async {
                        await widget.onClearAll();
                        if (mounted) {
                          setState(() => _confirmClear = false);
                          showAppToast(context, 'All products and sales cleared.');
                        }
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.red,
                        foregroundColor: Colors.white,
                        minimumSize: const Size(0, 40),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Confirm Clear All'),
                    ),
                  ] else
                    TextButton.icon(
                      onPressed: () => setState(() => _confirmClear = true),
                      icon: Icon(Icons.delete_outline, size: 16, color: context.redText),
                      label: Text('Clear All Data',
                          style: AppTypography.sans(
                              size: 13,
                              weight: FontWeight.w500,
                              color: context.redText)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _card(BuildContext context, {required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.surfaceColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
      ),
      child: child,
    );
  }

  Widget _errorBanner(BuildContext context, String text) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.isDark ? const Color(0xFF450A0A) : AppColors.redBgLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: context.isDark ? const Color(0xFF7F1D1D) : AppColors.redBorderLight,
        ),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, size: 18, color: context.redText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: AppTypography.sans(size: 13, color: context.redText)),
          ),
        ],
      ),
    );
  }
}
