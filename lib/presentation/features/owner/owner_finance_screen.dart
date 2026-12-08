import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/owner_repository.dart';
import '../../../domain/providers/owner_property_selection.dart';

class _FinanceData {
  const _FinanceData(this.properties, this.invoices, this.expenses);
  final List<Map<String, dynamic>> properties;
  final List<Map<String, dynamic>> invoices;
  final List<Map<String, dynamic>> expenses;
}

class OwnerFinanceScreen extends StatefulWidget {
  const OwnerFinanceScreen({super.key});

  @override
  State<OwnerFinanceScreen> createState() => _OwnerFinanceScreenState();
}

class _OwnerFinanceScreenState extends State<OwnerFinanceScreen> {
  late Future<_FinanceData> _data;
  bool _yearToDate = false;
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

  void _load() {
    _data = Future.wait([
      _repository.listOwnerProperties(),
      _repository.listOwnerInvoices(),
      _repository.listOwnerExpenses(),
    ]).then((values) => _FinanceData(values[0], values[1], values[2]));
  }

  Future<void> _refresh() async {
    setState(_load);
    try {
      await _data;
    } catch (_) {}
  }

  int _sum(List<Map<String, dynamic>> rows,
          bool Function(Map<String, dynamic>) test, String key) =>
      rows
          .where(test)
          .fold<int>(0, (sum, row) => sum + ((row[key] as num?)?.toInt() ?? 0));

  DateTime? _date(Map<String, dynamic> row, String field) =>
      DateTime.tryParse(row[field]?.toString() ?? '');

  List<DateTime> _monthsToShow() {
    final now = DateTime.now();
    if (_yearToDate) {
      return List.generate(now.month, (index) => DateTime(now.year, index + 1));
    }
    return List.generate(
        6, (index) => DateTime(now.year, now.month - 5 + index));
  }

  int _incomeForMonth(List<Map<String, dynamic>> invoices, DateTime month) =>
      invoices.where((row) {
        final date = _date(row, 'created_at');
        return row['status'] == 'paid' &&
            date != null &&
            date.year == month.year &&
            date.month == month.month;
      }).fold<int>(0, (sum, row) {
        final recorded = (row['paid_amount'] as num?)?.toInt() ?? 0;
        final amount = (row['amount'] as num?)?.toInt() ?? 0;
        final lateFee = (row['late_fee'] as num?)?.toInt() ?? 0;
        return sum + (recorded > 0 ? recorded : amount + lateFee);
      });

  int _paidValue(Map<String, dynamic> row) {
    final recorded = (row['paid_amount'] as num?)?.toInt() ?? 0;
    if (recorded > 0) return recorded;
    return ((row['amount'] as num?)?.toInt() ?? 0) +
        ((row['late_fee'] as num?)?.toInt() ?? 0);
  }

  int _remaining(Map<String, dynamic> row) {
    final amount = (row['amount'] as num?)?.toInt() ?? 0;
    final lateFee = (row['late_fee'] as num?)?.toInt() ?? 0;
    final paid = (row['paid_amount'] as num?)?.toInt() ?? 0;
    return (amount + lateFee - paid).clamp(0, 1 << 62).toInt();
  }

  String _compactRupiah(int amount) {
    if (amount >= 1000000000) {
      return '${(amount / 1000000000).toStringAsFixed(1).replaceAll('.', ',')} M';
    }
    if (amount >= 1000000) {
      return '${(amount / 1000000).toStringAsFixed(1).replaceAll('.', ',')} jt';
    }
    return _currency.format(amount);
  }

  String _periodLabel(List<DateTime> months) {
    if (months.isEmpty) return '';
    final first = DateFormat('MMM', 'id_ID').format(months.first);
    final last = DateFormat('MMM yyyy', 'id_ID').format(months.last);
    return '$first – $last';
  }

  Future<void> _shareExcel(_FinanceData data) async {
    String cell(Object? value) =>
        '"${(value?.toString() ?? '').replaceAll('"', '""')}"';
    final records = <List<Object?>>[
      ['Tanggal', 'Jenis', 'Keterangan', 'Jumlah', 'Status'],
      ...data.invoices.map((row) => [
            row['created_at']?.toString().split('T').first ?? '-',
            'Tagihan',
            row['listing_name']?.toString() ?? 'Tagihan kos',
            (row['amount'] as num?)?.toInt() ?? 0,
            row['status']?.toString() ?? '-',
          ]),
      ...data.expenses.map((row) => [
            row['spent_on']?.toString() ?? '-',
            'Pengeluaran',
            row['description']?.toString() ?? '-',
            -((row['amount'] as num?)?.toInt() ?? 0),
            'Tercatat',
          ]),
    ];
    final csv = records.map((row) => row.map(cell).join(',')).join('\r\n');
    final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]);
    await Share.shareXFiles(
      [
        XFile.fromData(
          bytes,
          mimeType: 'text/csv',
          name: 'laporan_keuangan.csv',
        ),
      ],
      subject: 'Laporan keuangan kos',
    );
  }

  Future<void> _addExpense(List<Map<String, dynamic>> properties) async {
    if (properties.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content:
                Text('Tambahkan profil kos sebelum mencatat pengeluaran.')),
      );
      return;
    }
    final description = TextEditingController();
    final amount = TextEditingController();
    final selection = context.read<OwnerPropertySelection>();
    selection.selectFirstAvailable(properties);
    final listingId = selection.propertyId!;
    var spentOn = DateTime.now();
    String? formError;
    final result = await showDialog<List<String>>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, setDialog) => AlertDialog(
          title: const Text('Catat pengeluaran'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Kos aktif: ${selection.propertyName ?? 'Kos'}'),
              TextField(
                controller: description,
                decoration: const InputDecoration(labelText: 'Keterangan *'),
              ),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Jumlah (Rp) *'),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Tanggal pengeluaran'),
                subtitle: Text(DateFormat('dd MMM yyyy').format(spentOn)),
                trailing: const Icon(Icons.calendar_month),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: dialog,
                    initialDate: spentOn,
                    firstDate: DateTime(2000),
                    lastDate: DateTime.now(),
                  );
                  if (picked != null) setDialog(() => spentOn = picked);
                },
              ),
              if (formError != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(formError!,
                      style:
                          TextStyle(color: Theme.of(dialog).colorScheme.error)),
                ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Batal')),
            FilledButton(
              onPressed: () {
                final parsed = int.tryParse(amount.text);
                if (description.text.trim().isNotEmpty &&
                    parsed != null &&
                    parsed > 0) {
                  Navigator.pop(dialog, [
                    listingId,
                    description.text.trim(),
                    '$parsed',
                    spentOn.toIso8601String()
                  ]);
                } else {
                  setDialog(() =>
                      formError = 'Isi keterangan dan jumlah yang valid.');
                }
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) {
      description.dispose();
      amount.dispose();
      return;
    }
    try {
      await _repository.addExpense(
        listingId: result[0],
        description: result[1],
        amount: int.parse(result[2]),
        spentOn: DateTime.parse(result[3]),
      );
      if (!mounted) return;
      setState(_load);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengeluaran berhasil dicatat.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pengeluaran gagal disimpan: $error')),
        );
      }
    } finally {
      description.dispose();
      amount.dispose();
    }
  }

  Future<void> _printReport(_FinanceData data) async {
    final doc = pw.Document();
    final income = _sum(data.invoices, (r) => r['status'] == 'paid', 'amount');
    final expenses = _sum(data.expenses, (_) => true, 'amount');
    doc.addPage(pw.MultiPage(
        build: (_) => [
              pw.Text('Laporan Keuangan Kos',
                  style: const pw.TextStyle(
                      fontSize: 22, fontWeight: pw.FontWeight.bold)),
              pw.SizedBox(height: 8),
              pw.Text(
                  'Dicetak ${DateFormat('dd MMMM yyyy', 'id_ID').format(DateTime.now())}'),
              pw.SizedBox(height: 12),
              pw.Text('Pemasukan lunas: ${_currency.format(income)}'),
              pw.Text('Pengeluaran tercatat: ${_currency.format(expenses)}'),
              pw.Text('Saldo bersih: ${_currency.format(income - expenses)}'),
              pw.SizedBox(height: 16),
              pw.Text('Daftar transaksi',
                  style: const pw.TextStyle(fontWeight: pw.FontWeight.bold)),
              pw.TableHelper.fromTextArray(
                headers: const ['Tanggal', 'Jenis', 'Keterangan', 'Jumlah'],
                data: [
                  ...data.invoices.map((r) => [
                        r['created_at']?.toString().split('T').first ?? '-',
                        r['status'] == 'paid' ? 'Pemasukan' : 'Tagihan',
                        r['listing_name']?.toString() ?? 'Tagihan kos',
                        _currency.format((r['amount'] as num?) ?? 0),
                      ]),
                  ...data.expenses.map((r) => [
                        r['spent_on']?.toString() ?? '-',
                        'Pengeluaran',
                        r['description']?.toString() ?? '-',
                        _currency.format((r['amount'] as num?) ?? 0),
                      ]),
                ],
              ),
            ]));
    await Printing.layoutPdf(onLayout: (_) => doc.save());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: FutureBuilder<_FinanceData>(
          future: _data,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: SelectableText(
                    'Data keuangan gagal dimuat: ${snapshot.error}\n\n'
                    'Untuk tabel pengeluaran, terapkan SQL supabase/compat/owner_expenses.sql setelah migrasi backend.',
                  ),
                ),
              );
            }
            final rawData = snapshot.data!;
            final selection = context.watch<OwnerPropertySelection>();
            final data = _FinanceData(
              rawData.properties,
              selection.propertyId == null
                  ? rawData.invoices
                  : rawData.invoices
                      .where((row) =>
                          row['listing_id']?.toString() == selection.propertyId)
                      .toList(),
              selection.propertyId == null
                  ? rawData.expenses
                  : rawData.expenses
                      .where((row) =>
                          row['listing_id']?.toString() == selection.propertyId)
                      .toList(),
            );
            final months = _monthsToShow();
            final totalIncome = months.fold<int>(
              0,
              (sum, month) => sum + _incomeForMonth(data.invoices, month),
            );
            final average = months.isEmpty ? 0 : totalIncome ~/ months.length;
            final month = months.isEmpty ? DateTime.now() : months.last;
            final monthInvoices = data.invoices.where((row) {
              // The report groups invoices by issue/transaction date, matching
              // the date displayed in the transaction list and income chart.
              final date = _date(row, 'created_at') ?? _date(row, 'due_at');
              return date != null &&
                  date.year == month.year &&
                  date.month == month.month;
            }).toList();
            final paidRows =
                monthInvoices.where((row) => row['status'] == 'paid').toList();
            final unpaidRows = monthInvoices
                .where((row) => row['status'] == 'unpaid')
                .toList();
            final today = DateUtils.dateOnly(DateTime.now());
            final overdueRows = unpaidRows.where((row) {
              final due = _date(row, 'due_at');
              return due != null && DateUtils.dateOnly(due).isBefore(today);
            }).toList();
            final unpaidCurrentRows =
                unpaidRows.where((row) => !overdueRows.contains(row)).toList();
            final paidAmount = paidRows.fold<int>(
              0,
              (sum, row) => sum + _paidValue(row),
            );
            final unpaidAmount = unpaidCurrentRows.fold<int>(
              0,
              (sum, row) => sum + _remaining(row),
            );
            final overdueAmount = overdueRows.fold<int>(
              0,
              (sum, row) => sum + _remaining(row),
            );
            final properties = data.properties
                .where((row) =>
                    selection.propertyId == null ||
                    row['id']?.toString() == selection.propertyId)
                .toList();
            final theme = Theme.of(context);
            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                children: [
                  Row(children: [
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () => context.go('/pemilik/lainnya'),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          shape: const CircleBorder(),
                          backgroundColor: theme.colorScheme.surface,
                        ),
                        child: const Icon(Icons.arrow_back),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Laporan keuangan',
                              style: theme.textTheme.titleLarge),
                          Text(
                            selection.propertyName ?? 'Semua kos',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Muat ulang',
                      onPressed: _refresh,
                      icon: const Icon(Icons.refresh),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  Row(children: [
                    _periodChip('6 bulan', !_yearToDate, () {
                      setState(() => _yearToDate = false);
                    }),
                    const SizedBox(width: 8),
                    _periodChip('Tahun ini', _yearToDate, () {
                      setState(() => _yearToDate = true);
                    }),
                  ]),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Total pemasukan ${_periodLabel(months)}',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onPrimary
                                .withValues(alpha: .8),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _compactRupiah(totalIncome),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: theme.colorScheme.onPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Rata-rata ${_compactRupiah(average)} per bulan',
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: theme.colorScheme.onPrimary
                                .withValues(alpha: .8),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Pemasukan per bulan (juta Rp)',
                              style: theme.textTheme.titleSmall),
                          const SizedBox(height: 10),
                          SizedBox(height: 145, child: _chart(data, months)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Status tagihan ${DateFormat('MMMM', 'id_ID').format(month)}',
                            style: theme.textTheme.titleSmall,
                          ),
                          const SizedBox(height: 4),
                          _statusAmountRow('Lunas', paidAmount),
                          Divider(height: 1, color: theme.dividerColor),
                          _statusAmountRow('Belum dibayar', unpaidAmount),
                          Divider(height: 1, color: theme.dividerColor),
                          _statusAmountRow('Terlambat', overdueAmount,
                              color: AppTheme.error),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(children: [
                    Expanded(
                      child:
                          Text('Transaksi', style: theme.textTheme.titleLarge),
                    ),
                    TextButton.icon(
                      onPressed: () => _addExpense(properties),
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Pengeluaran'),
                    ),
                  ]),
                  ..._transactionCards(data),
                ],
              ),
            );
          },
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
              border: Border(
                top: BorderSide(color: Theme.of(context).dividerColor),
              ),
            ),
            child: Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () async {
                    final data = await _data;
                    if (mounted) await _printReport(data);
                  },
                  icon: const Icon(Icons.picture_as_pdf_outlined),
                  label: const Text('Unduh PDF'),
                  style:
                      OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    try {
                      final data = await _data;
                      if (mounted) await _shareExcel(data);
                    } catch (error) {
                      if (mounted) {
                        messenger.showSnackBar(SnackBar(
                            content: Text('Laporan gagal diekspor: $error')));
                      }
                    }
                  },
                  icon: const Icon(Icons.table_view_outlined),
                  label: const Text('Unduh Excel'),
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _periodChip(String label, bool selected, VoidCallback onTap) =>
      ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        labelStyle: TextStyle(
          fontWeight: FontWeight.w600,
          color: selected
              ? Theme.of(context).colorScheme.onPrimary
              : Theme.of(context).colorScheme.onSurface,
        ),
        selectedColor: Theme.of(context).colorScheme.primary,
        backgroundColor: Theme.of(context).colorScheme.surface,
        side: BorderSide(color: Theme.of(context).dividerColor),
        showCheckmark: false,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      );

  Widget _statusAmountRow(String label, int value, {Color? color}) => SizedBox(
        height: 36,
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(
            _compactRupiah(value),
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: color,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ]),
      );

  Widget _chart(_FinanceData data, List<DateTime> months) {
    final incomes = months
        .map((month) => _incomeForMonth(data.invoices, month))
        .toList(growable: false);
    final maxIncome =
        incomes.fold<int>(0, (max, value) => value > max ? value : max);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: List.generate(months.length, (index) {
        final income = incomes[index];
        final barHeight = maxIncome == 0
            ? 3.0
            : (income / maxIncome * 82).clamp(3.0, 82.0).toDouble();
        final current = index == months.length - 1;
        return Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                income == 0 ? '—' : (income / 1000000).toStringAsFixed(1),
                maxLines: 1,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: months.length > 6 ? 9 : 10,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 5),
              Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Container(
                    width: months.length > 6 ? 16 : 28,
                    height: barHeight,
                    decoration: BoxDecoration(
                      color: current ? AppTheme.teal : AppTheme.mint,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(8),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                DateFormat('MMM', 'id_ID').format(months[index]),
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontSize: months.length > 6 ? 9 : 10,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        );
      }),
    );
  }

  List<Widget> _transactionCards(_FinanceData data) {
    final rows = <Map<String, dynamic>>[
      ...data.invoices.map((row) => {...row, '_type': 'invoice'}),
      ...data.expenses.map((row) => {...row, '_type': 'expense'}),
    ]..sort((a, b) => (b['_type'] == 'expense'
            ? b['spent_on']
            : b['created_at'])
        .toString()
        .compareTo((a['_type'] == 'expense' ? a['spent_on'] : a['created_at'])
            .toString()));
    if (rows.isEmpty) {
      return const [Card(child: ListTile(title: Text('Belum ada transaksi.')))];
    }
    return rows.take(30).map((row) {
      final expense = row['_type'] == 'expense';
      final amount = (row['amount'] as num?)?.toInt() ?? 0;
      return Card(
        child: ListTile(
          leading: Icon(expense ? Icons.trending_down : Icons.trending_up,
              color: expense ? AppTheme.error : AppTheme.success),
          title: Text(expense
              ? row['description']?.toString() ?? 'Pengeluaran'
              : row['listing_name']?.toString() ?? 'Tagihan kos'),
          subtitle: Text(expense
              ? '${row['spent_on']} • Pengeluaran'
              : '${row['created_at']?.toString().split('T').first ?? '-'} • ${row['status']}'),
          trailing: Text('${expense ? '-' : '+'}${_currency.format(amount)}'),
        ),
      );
    }).toList();
  }
}
