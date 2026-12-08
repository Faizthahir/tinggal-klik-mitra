import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/repositories/owner_repository.dart';

class OwnerInvoiceDetailScreen extends StatefulWidget {
  const OwnerInvoiceDetailScreen({super.key, required this.invoice});

  final Map<String, dynamic> invoice;

  @override
  State<OwnerInvoiceDetailScreen> createState() =>
      _OwnerInvoiceDetailScreenState();
}

class _OwnerInvoiceDetailScreenState extends State<OwnerInvoiceDetailScreen> {
  bool _markedPaid = false;

  Map<String, dynamic> get invoice => widget.invoice;
  bool get _isPaid =>
      _markedPaid || const {'paid', 'lunas'}.contains(invoice['status']);
  bool get _needsReview => invoice['payment_submission_status'] == 'pending';

  int get _amount => (invoice['amount'] as num?)?.toInt() ?? 0;
  int get _fine => (invoice['late_fee'] as num?)?.toInt() ?? 0;
  int get _paid => _markedPaid
      ? _amount + _fine
      : (invoice['paid_amount'] as num?)?.toInt() ?? 0;
  int get _balance => (_amount + _fine - _paid).clamp(0, 1 << 62).toInt();
  DateTime? get _due => DateTime.tryParse(invoice['due_at']?.toString() ?? '');

  static final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = _due;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail invoice'),
        leading: IconButton(
          tooltip: 'Kembali ke tagihan',
          onPressed: () => context.pop(_markedPaid),
          icon: const Icon(Icons.arrow_back),
        ),
      ),
      body: SafeArea(
        bottom: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.s20,
                AppSpacing.s12,
                AppSpacing.s20,
                AppSpacing.s20,
              ),
              children: [
                _paymentStatusCard(theme),
                const SizedBox(height: AppSpacing.s12),
                _propertyCard(theme, date),
                const SizedBox(height: AppSpacing.s12),
                _billCard(theme),
                const SizedBox(height: AppSpacing.s12),
                Text(
                  'Penghuni dapat membayar melalui metode yang tersedia dan mengirim bukti pembayaran. Pembayaran transfer perlu dicocokkan sebelum disetujui.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: _actions(theme),
    );
  }

  Widget _paymentStatusCard(ThemeData theme) {
    final isPaid = _isPaid;
    final isReview = !isPaid && _needsReview;
    final start = isPaid
        ? const Color(0xFF1F4A41)
        : isReview
            ? const Color(0xFF92400E)
            : theme.colorScheme.primary;
    final end = isPaid
        ? const Color(0xFF2F6B5E)
        : isReview
            ? const Color(0xFFB45309)
            : theme.colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [start, end],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: isPaid
                ? const Color(0xFF7EE2B8)
                : Colors.white.withValues(alpha: .18),
            foregroundColor: isPaid ? const Color(0xFF1F4A41) : Colors.white,
            child: Icon(
              isPaid
                  ? Icons.check_rounded
                  : isReview
                      ? Icons.fact_check_outlined
                      : Icons.receipt_long_outlined,
              size: 26,
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Status pembayaran',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: .8),
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  isPaid
                      ? 'Lunas'
                      : isReview
                          ? 'Perlu dicek'
                          : 'Belum bayar',
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  isPaid ? 'Total dibayar' : 'Sisa tagihan',
                  textAlign: TextAlign.end,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white.withValues(alpha: .8),
                  ),
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  _currency.format(isPaid ? _paid : _balance),
                  textAlign: TextAlign.end,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _propertyCard(ThemeData theme, DateTime? date) {
    final name = invoice['listing_name']?.toString() ?? 'Kos';
    final address = invoice['listing_address']?.toString() ?? '';
    final roomLabel = invoice['room_label']?.toString();
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s16,
          vertical: AppSpacing.s12,
        ),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          )),
                      if (address.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          address,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                if (date != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s8,
                      vertical: AppSpacing.s4,
                    ),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _isPaid
                          ? 'Selesai'
                          : 'Kamar${roomLabel == null || roomLabel.isEmpty ? '' : ' $roomLabel'} · ${_dueLabel(date)}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            Divider(height: 1, color: theme.dividerColor),
            const SizedBox(height: AppSpacing.s12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      _metaItem(theme, 'Nomor invoice', _invoiceNumber),
                      const SizedBox(height: AppSpacing.s12),
                      _metaItem(
                          theme, 'Terbit', _formatDate(invoice['created_at'])),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    children: [
                      _metaItem(
                        theme,
                        'Penghuni',
                        invoice['customer_name']?.toString() ?? 'Penghuni',
                      ),
                      const SizedBox(height: AppSpacing.s12),
                      _metaItem(
                          theme, 'Jatuh tempo', _formatDate(invoice['due_at'])),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _metaItem(ThemeData theme, String label, String value) => Align(
        alignment: Alignment.centerLeft,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                )),
            const SizedBox(height: AppSpacing.s4),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );

  Widget _billCard(ThemeData theme) => Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s16,
            vertical: AppSpacing.s12,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Rincian tagihan',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  )),
              const SizedBox(height: AppSpacing.s12),
              _amountRow(theme, 'Sewa kamar', _currency.format(_amount)),
              _amountRow(theme, 'Denda keterlambatan', _currency.format(_fine)),
              if (_paid > 0) ...[
                const SizedBox(height: AppSpacing.s4),
                _amountRow(
                  theme,
                  '✓  Sudah dibayar',
                  '- ${_currency.format(_paid)}',
                  valueColor: theme.colorScheme.primary,
                ),
              ],
              const SizedBox(height: AppSpacing.s8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s12,
                  vertical: AppSpacing.s12,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _isPaid ? 'Sisa tagihan' : 'Total tagihan',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onPrimaryContainer,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.s8),
                    Text(
                      _currency.format(_isPaid ? _balance : _amount + _fine),
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _amountRow(
    ThemeData theme,
    String label,
    String value, {
    Color? valueColor,
  }) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.s4),
        child: Row(
          children: [
            Expanded(
              child: Text(label,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  )),
            ),
            const SizedBox(width: AppSpacing.s8),
            Text(value,
                textAlign: TextAlign.end,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: valueColor,
                  fontWeight: FontWeight.w600,
                )),
          ],
        ),
      );

  Widget _actions(ThemeData theme) => Container(
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          border: Border(top: BorderSide(color: theme.dividerColor)),
        ),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s20,
          AppSpacing.s12,
          AppSpacing.s20,
          AppSpacing.s12,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _share(context),
                    icon: const Icon(Icons.chat_outlined, size: 18),
                    label: const Text('Kirim WhatsApp'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _download(context),
                    icon: const Icon(Icons.download_outlined, size: 18),
                    label: const Text('Unduh PDF'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                ),
              ],
            ),
            if (!_isPaid) ...[
              const SizedBox(height: AppSpacing.s8),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _needsReview ? null : () => _markCashPaid(context),
                  icon: Icon(_needsReview
                      ? Icons.hourglass_top_rounded
                      : Icons.payments_outlined),
                  label: Text(_needsReview
                      ? 'Menunggu pemeriksaan bukti'
                      : 'Tandai lunas tunai'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.s8),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => context.pop(_markedPaid),
                icon: const Icon(Icons.arrow_back),
                label: const Text('Kembali ke tagihan'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  String get _invoiceNumber {
    final id = invoice['id']?.toString() ?? '';
    final number = id.length > 8 ? id.substring(0, 8) : id;
    return 'INV-${number.toUpperCase()}';
  }

  String _dueLabel(DateTime due) {
    final days = DateUtils.dateOnly(due)
        .difference(DateUtils.dateOnly(DateTime.now()))
        .inDays;
    if (_isPaid) return 'Selesai';
    if (_needsReview) return 'Perlu dicek';
    return days < 0 ? 'Terlambat ${days.abs()} hari' : 'H-$days';
  }

  String _formatDate(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null ? '—' : DateFormat('d MMM yyyy', 'id_ID').format(date);
  }

  Future<void> _share(BuildContext context) async {
    final message = 'Tagihan $_invoiceNumber untuk '
        '${invoice['customer_name'] ?? 'penghuni'} sebesar '
        '${_currency.format(_balance)}.';
    await Share.share(message, subject: 'Tagihan kos');
  }

  Future<void> _download(BuildContext context) async {
    final pdf = pw.Document();
    pdf.addPage(pw.Page(
        build: (_) => pw.Column(children: [
              pw.Text('INVOICE KOS',
                  style: const pw.TextStyle(
                      fontSize: 20, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 20),
              pw.Text('Nomor: $_invoiceNumber'),
              pw.Text('Kos: ${invoice['listing_name'] ?? 'Kos'}'),
              pw.Text('Penghuni: ${invoice['customer_name'] ?? 'Penghuni'}'),
              pw.Text('Jatuh tempo: ${_formatDate(invoice['due_at'])}'),
              pw.SizedBox(height: 12),
              pw.Text('Sewa kamar: ${_currency.format(_amount)}'),
              pw.Text('Denda: ${_currency.format(_fine)}'),
              pw.Text('Sudah dibayar: ${_currency.format(_paid)}'),
              pw.Text('Sisa: ${_currency.format(_balance)}'),
            ])));
    await Printing.layoutPdf(onLayout: (_) => pdf.save());
  }

  Future<void> _markCashPaid(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Tandai tagihan lunas?'),
        content: const Text('Pastikan pembayaran tunai sudah diterima.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Tandai lunas'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await context
          .read<OwnerRepository>()
          .markInvoicePaid(invoice['id'] as String);
      if (!context.mounted) return;
      setState(() => _markedPaid = true);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tagihan ditandai lunas.')),
      );
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Tagihan gagal ditandai lunas: $error')),
        );
      }
    }
  }
}
