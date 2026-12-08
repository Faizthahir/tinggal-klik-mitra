import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/empty_state.dart';
import '../../../data/repositories/owner_repository.dart';
import '../../../domain/providers/owner_property_selection.dart';

class OwnerInvoicesScreen extends StatefulWidget {
  const OwnerInvoicesScreen({super.key});

  @override
  State<OwnerInvoicesScreen> createState() => _OwnerInvoicesScreenState();
}

class _OwnerInvoicesScreenState extends State<OwnerInvoicesScreen> {
  late Future<List<Map<String, dynamic>>> _invoices;
  String _filter = 'all';
  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  OwnerRepository get _repository => context.read<OwnerRepository>();

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() => _invoices = _repository.listOwnerInvoices();

  Future<void> _refresh() async {
    setState(_load);
    try {
      await _invoices;
    } catch (_) {}
  }

  int _amount(Map<String, dynamic> row) =>
      (row['amount'] as num?)?.toInt() ?? (row['total'] as num?)?.toInt() ?? 0;

  int _fine(Map<String, dynamic> row) =>
      (row['late_fee'] as num?)?.toInt() ?? 0;

  int _paidAmount(Map<String, dynamic> row) =>
      (row['paid_amount'] as num?)?.toInt() ?? 0;

  int _balance(Map<String, dynamic> row) =>
      (_amount(row) + _fine(row) - _paidAmount(row)).clamp(0, 1 << 62).toInt();

  DateTime? _due(Map<String, dynamic> row) =>
      DateTime.tryParse(row['due_at']?.toString() ?? '');

  bool _isPaid(Map<String, dynamic> row) =>
      const {'paid', 'lunas'}.contains(row['status']?.toString());

  bool _isCancelled(Map<String, dynamic> row) => const {
        'cancelled',
        'dibatalkan',
        'void'
      }.contains(row['status']?.toString());

  bool _isUnpaid(Map<String, dynamic> row) =>
      !_isPaid(row) && !_isCancelled(row);

  bool _needsReview(Map<String, dynamic> row) =>
      row['payment_submission_status'] == 'pending';

  bool _isLate(Map<String, dynamic> row) {
    final due = _due(row);
    return _isUnpaid(row) &&
        !_needsReview(row) &&
        (row['status']?.toString() == 'terlambat' ||
            due != null &&
                due.isBefore(DateTime.now()) &&
                !DateUtils.isSameDay(due, DateTime.now()));
  }

  String _status(Map<String, dynamic> row) {
    if (_isPaid(row)) return 'Lunas';
    if (_isCancelled(row)) return 'Dibatalkan';
    if (_needsReview(row)) return 'Perlu dicek';
    if (_isLate(row)) return 'Terlambat';
    final due = _due(row);
    if (due == null) return 'Belum bayar';
    final days = DateUtils.dateOnly(due)
        .difference(DateUtils.dateOnly(DateTime.now()))
        .inDays;
    return days > 0 ? 'Belum bayar H-$days' : 'Jatuh tempo hari ini';
  }

  Future<void> _createInvoice() async {
    try {
      final selection = context.read<OwnerPropertySelection>();
      final candidates = (await _repository.listOwnerInvoiceCandidates())
          .where((row) =>
              selection.propertyId == null ||
              row['listing_id']?.toString() == selection.propertyId)
          .toList();
      if (!mounted) return;
      if (candidates.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('Belum ada booking diterima yang belum memiliki tagihan.'),
          ),
        );
        return;
      }
      var bookingId = candidates.first['id'] as String;
      var dueAt =
          DateUtils.dateOnly(DateTime.now().add(const Duration(days: 30)));
      final values = await showDialog<List<String>>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (dialog, setDialog) {
            final selected =
                candidates.firstWhere((row) => row['id'] == bookingId);
            return AlertDialog(
              title: const Text('Buat tagihan'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButtonFormField<String>(
                  initialValue: bookingId,
                  isExpanded: true,
                  decoration:
                      const InputDecoration(labelText: 'Penghuni dan kos'),
                  items: candidates
                      .map((row) => DropdownMenuItem(
                            value: row['id'] as String,
                            child: Text(
                              '${row['customer_name'] ?? 'Penghuni'} · ${row['listing_name'] ?? 'Kos'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setDialog(() => bookingId = value);
                  },
                ),
                const SizedBox(height: AppSpacing.s12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                      'Nominal: ${_currency.format(selected['amount'] ?? 0)} per bulan'),
                ),
                TextButton.icon(
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: dialog,
                      initialDate: dueAt,
                      firstDate: DateUtils.dateOnly(DateTime.now()),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                    );
                    if (date != null) setDialog(() => dueAt = date);
                  },
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(
                      'Jatuh tempo: ${DateFormat('d MMM yyyy', 'id_ID').format(dueAt)}'),
                ),
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialog),
                    child: const Text('Batal')),
                FilledButton(
                    onPressed: () => Navigator.pop(
                        dialog, [bookingId, dueAt.toIso8601String()]),
                    child: const Text('Buat tagihan')),
              ],
            );
          },
        ),
      );
      if (values == null || !mounted) return;
      await _repository.createOwnerInvoice(
        bookingId: values[0],
        dueAt: DateTime.parse(values[1]),
      );
      if (!mounted) return;
      setState(_load);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tagihan berhasil dibuat.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tagihan gagal dibuat: $error')),
      );
    }
  }

  Future<void> _remind(Map<String, dynamic> row) async {
    final name = row['customer_name']?.toString() ?? 'Penghuni';
    final due = _due(row);
    final message = 'Halo $name, mengingatkan tagihan kos sebesar '
        '${_currency.format(_balance(row))}'
        '${due == null ? '' : ' yang jatuh tempo ${DateFormat('d MMMM yyyy', 'id_ID').format(due)}'}.';
    await Share.share(message, subject: 'Pengingat tagihan kos');
  }

  Future<void> _showInvoice(Map<String, dynamic> row) async {
    final changed = await context.push<bool>(
      '/pemilik/invoice-detail',
      extra: row,
    );
    if (changed == true && mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _createInvoice,
          backgroundColor: AppColors.accent,
          foregroundColor: AppColors.surface,
          icon: const Icon(Icons.add),
          label: const Text('Buat tagihan'),
        ),
        body: SafeArea(
          bottom: false,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            future: _invoices,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return _loadError(snapshot.error.toString());
              }
              final selection = context.watch<OwnerPropertySelection>();
              final allRows = snapshot.data ?? [];
              final rows = selection.propertyId == null
                  ? allRows
                  : allRows
                      .where((row) =>
                          row['listing_id']?.toString() == selection.propertyId)
                      .toList();
              final unpaid = rows.where(_isUnpaid).toList();
              final lateCount = unpaid.where(_isLate).length;
              final total =
                  unpaid.fold<int>(0, (sum, row) => sum + _balance(row));
              final shown = rows.where((row) {
                if (_filter == 'paid') return _isPaid(row);
                if (_filter == 'late') return _isLate(row);
                if (_filter == 'unpaid') return _isUnpaid(row);
                return true;
              }).toList();
              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.s20,
                    AppSpacing.s12,
                    AppSpacing.s20,
                    AppSpacing.s32,
                  ),
                  children: [
                    _pageHeader(rows, selection.propertyName),
                    const SizedBox(height: AppSpacing.s12),
                    _filterStrip(),
                    const SizedBox(height: AppSpacing.s12),
                    _totalCard(unpaid.length, total, lateCount),
                    const SizedBox(height: AppSpacing.s12),
                    if (shown.isEmpty)
                      const EmptyState(
                          title: 'Belum ada tagihan',
                          message: 'Tagihan penghuni akan muncul di sini.')
                    else
                      ...shown.map(_invoiceCard),
                  ],
                ),
              );
            },
          ),
        ),
      );

  Widget _pageHeader(List<Map<String, dynamic>> rows, String? propertyName) =>
      Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Tagihan',
                  style: Theme.of(context).textTheme.headlineLarge,
                ),
                const SizedBox(height: AppSpacing.s4),
                Text(
                  '${propertyName ?? rows.firstOrNull?['listing_name'] ?? 'Semua kos'} · ${DateFormat('MMMM yyyy', 'id_ID').format(DateTime.now())}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
          SizedBox.square(
            dimension: 48,
            child: IconButton(
              tooltip: 'Notifikasi dan booking masuk',
              onPressed: () => context.push('/pemilik/notifikasi'),
              style: IconButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.surface,
                foregroundColor: Theme.of(context).colorScheme.primary,
                side: BorderSide(color: Theme.of(context).colorScheme.outline),
              ),
              icon: const Icon(Icons.notifications_none_outlined),
            ),
          ),
        ],
      );

  Widget _filterStrip() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _filterChip('all', 'Semua'),
            const SizedBox(width: AppSpacing.s8),
            _filterChip('unpaid', 'Belum bayar'),
            const SizedBox(width: AppSpacing.s8),
            _filterChip('late', 'Terlambat'),
            const SizedBox(width: AppSpacing.s8),
            _filterChip('paid', 'Lunas'),
          ],
        ),
      );

  Widget _loadError(String message) => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Tagihan gagal dimuat: $message',
                  textAlign: TextAlign.center),
              const SizedBox(height: AppSpacing.s12),
              OutlinedButton.icon(
                onPressed: _refresh,
                icon: const Icon(Icons.refresh),
                label: const Text('Coba lagi'),
              ),
            ],
          ),
        ),
      );

  Widget _totalCard(int count, int total, int lateCount) => Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Belum dibayar',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      _currency.format(total),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          Theme.of(context).textTheme.headlineMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$count tagihan',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  Text(
                    '$lateCount terlambat',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: lateCount > 0
                              ? Theme.of(context).colorScheme.error
                              : Theme.of(context).colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _filterChip(String value, String label) => ChoiceChip(
        label: Text(label),
        selected: _filter == value,
        onSelected: (_) => setState(() => _filter = value),
      );

  Widget _invoiceCard(Map<String, dynamic> row) {
    final paid = _isPaid(row);
    final late = _isLate(row);
    final needsReview = _needsReview(row);
    final due = _due(row);
    final room = row['room_label']?.toString() ??
        row['room_number']?.toString() ??
        row['listing_name']?.toString() ??
        'Kos';
    final remind = !paid &&
        (late ||
            due != null &&
                DateUtils.dateOnly(due)
                        .difference(DateUtils.dateOnly(DateTime.now()))
                        .inDays <=
                    3);
    final detailLines = <String>[
      if (due != null) 'Tempo ${DateFormat('d MMM', 'id_ID').format(due)}',
      if (_fine(row) > 0) 'denda ${_currency.format(_fine(row))}',
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.s12),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${row['customer_name']?.toString() ?? 'Penghuni'} · $room',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                _InvoiceStatusPill(
                  label: _status(row),
                  paid: paid,
                  late: late,
                  cancelled: _isCancelled(row),
                  needsReview: needsReview,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              detailLines.isEmpty
                  ? 'Tanggal jatuh tempo belum diatur'
                  : detailLines.join(' · '),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: AppSpacing.s8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _currency.format(_balance(row)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: needsReview
                      ? () => context.push(
                            '/pemilik/konfirmasi-pembayaran',
                            extra: row,
                          )
                      : remind
                          ? () => _remind(row)
                          : () => _showInvoice(row),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.s8,
                    ),
                  ),
                  icon: Icon(
                    needsReview
                        ? Icons.fact_check_outlined
                        : remind
                            ? Icons.notifications_none_outlined
                            : Icons.receipt_long_outlined,
                    size: 20,
                  ),
                  label: Text(needsReview
                      ? 'Periksa bukti'
                      : remind
                          ? 'Kirim pengingat'
                          : 'Lihat invoice'),
                ),
              ],
            ),
            if (!paid && !late && !needsReview)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: () => context.push(
                    '/pemilik/konfirmasi-pembayaran',
                    extra: row,
                  ),
                  child: const Text('Periksa pembayaran'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _InvoiceStatusPill extends StatelessWidget {
  const _InvoiceStatusPill({
    required this.label,
    required this.paid,
    required this.late,
    required this.cancelled,
    required this.needsReview,
  });

  final String label;
  final bool paid;
  final bool late;
  final bool cancelled;
  final bool needsReview;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = needsReview
        ? (dark ? AppColors.darkWarningBg : AppColors.warningBg)
        : cancelled
            ? (dark ? AppColors.darkPrimaryContainer : AppColors.infoBg)
            : paid
                ? (dark ? AppColors.darkSuccessBg : AppColors.successBg)
                : late
                    ? (dark ? AppColors.darkErrorBg : AppColors.errorBg)
                    : (dark ? AppColors.darkWarningBg : AppColors.warningBg);
    final foreground = needsReview
        ? (dark ? AppColors.darkWarning : AppColors.warning)
        : cancelled
            ? (dark ? AppColors.darkPrimary : AppColors.info)
            : paid
                ? (dark ? AppColors.darkSuccess : AppColors.success)
                : late
                    ? (dark ? AppColors.darkError : AppColors.error)
                    : (dark ? AppColors.darkWarning : AppColors.warning);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s8,
        vertical: AppSpacing.s4,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}
