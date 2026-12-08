import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/repositories/owner_repository.dart';
import '../../../domain/providers/owner_property_selection.dart';

class OwnerOccupantsScreen extends StatefulWidget {
  const OwnerOccupantsScreen({super.key});

  @override
  State<OwnerOccupantsScreen> createState() => _OwnerOccupantsScreenState();
}

class _OwnerOccupantsScreenState extends State<OwnerOccupantsScreen> {
  late Future<_OccupantData> _occupants;
  final _search = TextEditingController();
  var _filter = 'active';

  @override
  void initState() {
    super.initState();
    _occupants = _load();
  }

  Future<_OccupantData> _load() async {
    final repository = context.read<OwnerRepository>();
    final values = await Future.wait([
      repository.listOwnerOccupants(),
      repository.listOwnerInvoices(),
    ]);
    return _OccupantData(tenants: values[0], invoices: values[1]);
  }

  Future<void> _refresh() async {
    final future = _load();
    setState(() => _occupants = future);
    try {
      await future;
    } catch (_) {}
  }

  Future<void> _print(List<Map<String, dynamic>> rows) async {
    final document = pw.Document();
    document.addPage(
      pw.MultiPage(
        build: (_) => [
          pw.Text(
            'Data Penghuni Kos',
            style: const pw.TextStyle(
              fontSize: 20,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 8),
          pw.Text(
            'Dicetak ${DateFormat('dd MMMM yyyy, HH:mm', 'id_ID').format(DateTime.now())}',
          ),
          pw.SizedBox(height: 16),
          pw.TableHelper.fromTextArray(
            headers: const ['No', 'Nama penghuni', 'Kos', 'Tanggal masuk'],
            data: [
              for (var index = 0; index < rows.length; index++)
                [
                  '${index + 1}',
                  rows[index]['customer_name']?.toString() ?? '-',
                  rows[index]['listing_name']?.toString() ?? '-',
                  rows[index]['move_in']?.toString() ?? '-',
                ],
            ],
          ),
        ],
      ),
    );
    await Printing.layoutPdf(onLayout: (_) => document.save());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: FutureBuilder<_OccupantData>(
            future: _occupants,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.s20),
                    child: Text(
                      'Data penghuni gagal dimuat: ${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                  ),
                );
              }

              final data = snapshot.data!;
              final selection = context.watch<OwnerPropertySelection>();
              final tenants = selection.propertyId == null
                  ? data.tenants
                  : data.tenants
                      .where((row) =>
                          row['listing_id']?.toString() == selection.propertyId)
                      .toList();
              final invoices = selection.propertyId == null
                  ? data.invoices
                  : data.invoices
                      .where((row) =>
                          row['listing_id']?.toString() == selection.propertyId)
                      .toList();
              final active = tenants
                  .where((row) =>
                      (row['occupancy_status'] ?? row['status']) == 'accepted')
                  .toList();
              final history = tenants
                  .where((row) =>
                      (row['occupancy_status'] ?? row['status']) == 'completed')
                  .toList();
              final lateCustomers = invoices
                  .where((invoice) {
                    final due =
                        DateTime.tryParse(invoice['due_at']?.toString() ?? '');
                    return invoice['status'] == 'unpaid' &&
                        due != null &&
                        DateUtils.dateOnly(due)
                            .isBefore(DateUtils.dateOnly(DateTime.now()));
                  })
                  .map((invoice) => invoice['customer_name']?.toString())
                  .toSet();
              final rows = switch (_filter) {
                'history' => history,
                _ => active,
              };
              final query = _search.text.trim().toLowerCase();
              final shown = rows.where((row) {
                final name =
                    row['customer_name']?.toString().toLowerCase() ?? '';
                final room = _roomLabel(row).toLowerCase();
                return query.isEmpty ||
                    name.contains(query) ||
                    room.contains(query);
              }).toList();
              final lateCount = active
                  .where((row) => lateCustomers.contains(
                        row['customer_name']?.toString(),
                      ))
                  .length;

              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.s20,
                    AppSpacing.s12,
                    AppSpacing.s20,
                    AppSpacing.s24,
                  ),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Penghuni',
                                style:
                                    Theme.of(context).textTheme.headlineLarge,
                              ),
                              const SizedBox(height: AppSpacing.s4),
                              Text(
                                '${selection.propertyName ?? 'Semua kos'} · ${active.length} aktif · $lateCount tagihan terlambat',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        _HeaderIconButton(
                          tooltip: 'Cetak data penghuni',
                          icon: Icons.print_outlined,
                          onPressed: () async {
                            try {
                              if (active.isNotEmpty) await _print(active);
                            } catch (error) {
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Data penghuni gagal dicetak: $error',
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    TextField(
                      controller: _search,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        hintText: 'Cari nama atau nomor kamar',
                        prefixIcon: Icon(Icons.search),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _filterChip('active', 'Aktif ${active.length}'),
                          const SizedBox(width: AppSpacing.s8),
                          _filterChip('history', 'Riwayat ${history.length}'),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s12),
                    if (shown.isEmpty)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpacing.s16),
                          child: Text(
                            _filter == 'history'
                                ? 'Riwayat penghuni belum tersedia.'
                                : 'Belum ada penghuni aktif pada pilihan ini.',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      )
                    else
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          children: [
                            for (var index = 0;
                                index < shown.length;
                                index++) ...[
                              if (index > 0)
                                Divider(
                                  height: 1,
                                  indent: AppSpacing.s16,
                                  endIndent: AppSpacing.s16,
                                  color: Theme.of(context).colorScheme.outline,
                                ),
                              _occupantRow(
                                shown[index],
                                lateCustomers.contains(
                                  shown[index]['customer_name']?.toString(),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        ),
      );

  String _roomLabel(Map<String, dynamic> row) =>
      row['room_label']?.toString() ?? row['room_number']?.toString() ?? '';

  Widget _filterChip(String value, String label) => ChoiceChip(
        label: Text(label),
        selected: _filter == value,
        onSelected: (_) {
          setState(() => _filter = value);
          if (value == 'history') _refresh();
        },
      );

  Widget _occupantRow(Map<String, dynamic> row, bool late) {
    final name = row['customer_name']?.toString() ?? 'Penghuni';
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .take(2)
        .map((part) => part.characters.first.toUpperCase())
        .join();
    final moveIn = DateTime.tryParse(row['move_in']?.toString() ?? '');
    final moveInLabel = moveIn == null
        ? 'tanggal masuk belum dicatat'
        : 'sejak ${DateFormat('d MMM yyyy', 'id_ID').format(moveIn)}';
    final dark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      onTap: () => context.push('/pemilik/chat'),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s12,
            vertical: AppSpacing.s8,
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: dark
                    ? AppColors.darkPrimaryContainer
                    : AppColors.primaryContainer,
                foregroundColor:
                    dark ? AppColors.darkPrimary : AppColors.primaryDark,
                child: Text(
                  initials.isEmpty ? 'P' : initials,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ),
              const SizedBox(width: AppSpacing.s12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text(
                      [
                        if (_roomLabel(row).isNotEmpty) _roomLabel(row),
                        moveInLabel
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              _OccupantStatusPill(late: late),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 48,
        child: IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          style: IconButton.styleFrom(
            backgroundColor: Theme.of(context).colorScheme.surface,
            side: BorderSide(color: Theme.of(context).colorScheme.outline),
          ),
          icon: Icon(icon),
        ),
      );
}

class _OccupantStatusPill extends StatelessWidget {
  const _OccupantStatusPill({required this.late});

  final bool late;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = late
        ? dark
            ? AppColors.darkErrorBg
            : AppColors.errorBg
        : dark
            ? AppColors.darkSuccessBg
            : AppColors.successBg;
    final foreground = late
        ? dark
            ? AppColors.darkError
            : AppColors.error
        : dark
            ? AppColors.darkSuccess
            : AppColors.primaryDark;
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
        late ? 'Terlambat' : 'Lunas',
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
            ),
      ),
    );
  }
}

class _OccupantData {
  const _OccupantData({required this.tenants, required this.invoices});

  final List<Map<String, dynamic>> tenants;
  final List<Map<String, dynamic>> invoices;
}
