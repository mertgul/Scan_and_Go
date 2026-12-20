import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../models/coupon.dart';
import '../../../models/product.dart';
import '../../../models/receipt.dart';
import '../../../providers/localization_provider.dart';
import '../../../services/admin_backup_service.dart';
import '../../../services/database_service.dart';

/// Admin paneli "Yedekleme" sekmesi.
///
/// Tam yedek (JSON), tablo bazlı CSV dışa aktarma ve JSON yedeğinden geri
/// yükleme işlemlerini sunar. Mevcut veri akışını değiştirmez; yalnızca
/// [AdminBackupService] üzerinden çalışır.
class BackupTab extends StatefulWidget {
  final List<Product> products;
  final List<Coupon> coupons;
  final List<Receipt> receipts;
  final bool isDark;
  final LocalizationProvider localization;

  const BackupTab({
    super.key,
    required this.products,
    required this.coupons,
    required this.receipts,
    required this.isDark,
    required this.localization,
  });

  @override
  State<BackupTab> createState() => _BackupTabState();
}

class _BackupTabState extends State<BackupTab> {
  String? _busyAction;

  bool get _isBusy => _busyAction != null;

  LocalizationProvider get _loc => widget.localization;

  Future<void> _runAction(String action, Future<void> Function() task) async {
    if (_isBusy) return;
    setState(() => _busyAction = action);
    try {
      await task();
    } catch (e) {
      if (mounted) {
        _showSnack(
          _loc.translate('backup_error', params: {'error': '$e'}),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _busyAction = null);
    }
  }

  Future<void> _exportFullBackup() async {
    await _runAction('full', () async {
      await AdminBackupService.shareFullBackup(
        products: widget.products,
        coupons: widget.coupons,
        stores: DatabaseService.stores,
        receipts: widget.receipts,
      );
      if (mounted) {
        _showSnack(_loc.translate('backup_export_success'));
      }
    });
  }

  Future<void> _exportProducts() async {
    await _runAction('products', () async {
      await AdminBackupService.shareProductsCsv(widget.products);
      if (mounted) _showSnack(_loc.translate('backup_export_success'));
    });
  }

  Future<void> _exportCoupons() async {
    await _runAction('coupons', () async {
      await AdminBackupService.shareCouponsCsv(widget.coupons);
      if (mounted) _showSnack(_loc.translate('backup_export_success'));
    });
  }

  Future<void> _exportReceipts() async {
    await _runAction('receipts', () async {
      await AdminBackupService.shareReceiptsCsv(widget.receipts);
      if (mounted) _showSnack(_loc.translate('backup_export_success'));
    });
  }

  Future<void> _openRestoreDialog() async {
    final result = await showDialog<BackupRestoreResult>(
      context: context,
      builder: (ctx) => _RestoreBackupDialog(
        isDark: widget.isDark,
        localization: widget.localization,
      ),
    );

    if (result != null && mounted) {
      final skippedText = result.skipped > 0
          ? ' ${_loc.translate('backup_restore_skipped', params: {'count': '${result.skipped}'})}'
          : '';
      _showSnack(
        '${_loc.translate('backup_restore_success', params: {
              'products': '${result.productsRestored}',
              'coupons': '${result.couponsRestored}',
            })}$skippedText',
      );
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.outfit()),
        backgroundColor: isError ? Colors.redAccent : Colors.teal.shade700,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final counts = _loc.translate('backup_counts', params: {
      'products': '${widget.products.length}',
      'coupons': '${widget.coupons.length}',
      'stores': '${DatabaseService.stores.length}',
      'receipts': '${widget.receipts.length}',
    });

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _HeaderCard(
            isDark: widget.isDark,
            title: _loc.translate('backup_tab_title'),
            subtitle: _loc.translate('backup_subtitle'),
            counts: counts,
          ),
          const SizedBox(height: 20),
          _SectionCard(
            isDark: widget.isDark,
            icon: Icons.archive_outlined,
            title: _loc.translate('backup_full_title'),
            description: _loc.translate('backup_full_desc'),
            child: _PrimaryActionButton(
              label: _loc.translate('backup_full_button'),
              icon: Icons.ios_share,
              loading: _busyAction == 'full',
              enabled: !_isBusy,
              onPressed: _exportFullBackup,
            ),
          ),
          const SizedBox(height: 20),
          _SectionCard(
            isDark: widget.isDark,
            icon: Icons.table_chart_outlined,
            title: _loc.translate('backup_csv_title'),
            description: _loc.translate('backup_csv_desc'),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _SecondaryActionButton(
                  label: _loc.translate('backup_products_csv'),
                  icon: Icons.inventory_2_outlined,
                  loading: _busyAction == 'products',
                  enabled: !_isBusy,
                  onPressed: _exportProducts,
                ),
                _SecondaryActionButton(
                  label: _loc.translate('backup_coupons_csv'),
                  icon: Icons.local_offer_outlined,
                  loading: _busyAction == 'coupons',
                  enabled: !_isBusy,
                  onPressed: _exportCoupons,
                ),
                _SecondaryActionButton(
                  label: _loc.translate('backup_receipts_csv'),
                  icon: Icons.receipt_long_outlined,
                  loading: _busyAction == 'receipts',
                  enabled: !_isBusy,
                  onPressed: _exportReceipts,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          _SectionCard(
            isDark: widget.isDark,
            icon: Icons.restore_page_outlined,
            title: _loc.translate('backup_restore_title'),
            description: _loc.translate('backup_restore_desc'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: widget.isDark
                        ? const Color(0xFF2C2A16)
                        : const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: widget.isDark
                          ? const Color(0xFF5C5526)
                          : const Color(0xFFFDE68A),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline,
                          size: 18, color: Colors.amber),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _loc.translate('backup_restore_only_note'),
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            color: widget.isDark
                                ? Colors.amber.shade200
                                : Colors.brown.shade700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _SecondaryActionButton(
                  label: _loc.translate('backup_restore_button'),
                  icon: Icons.upload_file_outlined,
                  loading: false,
                  enabled: !_isBusy,
                  onPressed: _openRestoreDialog,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  final bool isDark;
  final String title;
  final String subtitle;
  final String counts;

  const _HeaderCard({
    required this.isDark,
    required this.title,
    required this.subtitle,
    required this.counts,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF123A3A), const Color(0xFF1E1E1E)]
              : [const Color(0xFFE0F2F1), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.teal.shade900 : Colors.teal.shade100,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.teal.shade500.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(Icons.backup_outlined, color: Colors.teal),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                    color: isDark ? Colors.white : Colors.blueGrey.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            subtitle,
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isDark
                  ? Colors.black.withValues(alpha: 0.25)
                  : Colors.teal.shade50,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              counts,
              style: GoogleFonts.outfit(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.teal.shade200 : Colors.teal.shade800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final bool isDark;
  final IconData icon;
  final String title;
  final String description;
  final Widget child;

  const _SectionCard({
    required this.isDark,
    required this.icon,
    required this.title,
    required this.description,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.teal.shade500, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: isDark ? Colors.white : Colors.blueGrey.shade900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: GoogleFonts.outfit(
              fontSize: 13,
              color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
            ),
          ),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _PrimaryActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool loading;
  final bool enabled;
  final VoidCallback onPressed;

  const _PrimaryActionButton({
    required this.label,
    required this.icon,
    required this.loading,
    required this.enabled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: enabled ? onPressed : null,
        icon: loading
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : Icon(icon, size: 20),
        label: Text(
          label,
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.teal.shade600,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }
}

class _SecondaryActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool loading;
  final bool enabled;
  final VoidCallback onPressed;

  const _SecondaryActionButton({
    required this.label,
    required this.icon,
    required this.loading,
    required this.enabled,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: enabled ? onPressed : null,
      icon: loading
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(icon, size: 18),
      label: Text(label, style: GoogleFonts.outfit()),
      style: OutlinedButton.styleFrom(
        foregroundColor: Colors.teal.shade600,
        side: BorderSide(color: Colors.teal.shade300),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}

/// JSON yedeğini yapıştırarak geri yükleme diyaloğu.
class _RestoreBackupDialog extends StatefulWidget {
  final bool isDark;
  final LocalizationProvider localization;

  const _RestoreBackupDialog({
    required this.isDark,
    required this.localization,
  });

  @override
  State<_RestoreBackupDialog> createState() => _RestoreBackupDialogState();
}

class _RestoreBackupDialogState extends State<_RestoreBackupDialog> {
  final TextEditingController _controller = TextEditingController();
  bool _isRestoring = false;

  LocalizationProvider get _loc => widget.localization;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (text == null || text.trim().isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _loc.translate('backup_clipboard_empty'),
              style: GoogleFonts.outfit(),
            ),
            backgroundColor: Colors.orange.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }
    _controller.text = text;
  }

  Future<void> _confirmAndRestore() async {
    final raw = _controller.text.trim();
    if (raw.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            widget.isDark ? const Color(0xFF1E1E1E) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          _loc.translate('backup_restore_action'),
          style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        content: Text(
          _loc.translate('backup_restore_confirm_msg'),
          style: GoogleFonts.outfit(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              _loc.translate('cancel'),
              style: GoogleFonts.outfit(color: Colors.grey),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.teal.shade600,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              _loc.translate('backup_restore_action'),
              style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isRestoring = true);
    try {
      final result = await AdminBackupService.restoreFromJson(raw);
      if (mounted) Navigator.pop(context, result);
    } catch (e) {
      if (mounted) {
        setState(() => _isRestoring = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _loc.translate('backup_error', params: {'error': '$e'}),
              style: GoogleFonts.outfit(),
            ),
            backgroundColor: Colors.redAccent,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: widget.isDark ? const Color(0xFF1E1E1E) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        _loc.translate('backup_restore_dialog_title'),
        style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
      ),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _loc.translate('backup_restore_hint'),
              style: GoogleFonts.outfit(
                fontSize: 12,
                color: widget.isDark ? Colors.grey.shade400 : Colors.grey,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _controller,
              minLines: 8,
              maxLines: 14,
              style: GoogleFonts.shareTechMono(fontSize: 12),
              decoration: InputDecoration(
                hintText: '{\n  "format": "scan_and_go_backup",\n  ...\n}',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _isRestoring ? null : _pasteFromClipboard,
              icon: const Icon(Icons.content_paste, size: 18),
              label: Text(
                _loc.translate('backup_paste_clipboard'),
                style: GoogleFonts.outfit(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isRestoring ? null : () => Navigator.pop(context),
          child: Text(
            _loc.translate('cancel'),
            style: GoogleFonts.outfit(color: Colors.grey),
          ),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.teal.shade600,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: _isRestoring ? null : _confirmAndRestore,
          child: _isRestoring
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  _loc.translate('backup_restore_action'),
                  style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
                ),
        ),
      ],
    );
  }
}
