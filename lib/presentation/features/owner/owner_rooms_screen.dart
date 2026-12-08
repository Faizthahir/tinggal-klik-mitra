import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/repositories/owner_repository.dart';
import '../../../domain/providers/owner_property_selection.dart';

class OwnerRoomsScreen extends StatefulWidget {
  const OwnerRoomsScreen({super.key, this.onAddOccupant});

  final VoidCallback? onAddOccupant;

  @override
  State<OwnerRoomsScreen> createState() => _OwnerRoomsScreenState();
}

class _OwnerRoomsScreenState extends State<OwnerRoomsScreen> {
  late Future<List<Map<String, dynamic>>> _rooms;
  var _filter = 'all';
  String? _selectedId;
  var _refreshGeneration = 0;
  final _money = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  OwnerRepository get _repository => context.read<OwnerRepository>();

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() => _rooms = _repository.listOwnerRooms();

  Future<void> _refresh() async {
    try {
      await _refreshRooms();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Data kamar gagal diperbarui: $error')),
        );
      }
    }
  }

  Future<void> _refreshRooms() async {
    final generation = ++_refreshGeneration;
    try {
      final latestRooms = await _repository.listOwnerRooms();
      if (!mounted || generation != _refreshGeneration) return;
      setState(() {
        // Use a new completed Future so FutureBuilder always receives the
        // latest server snapshot, including when this page stays in a tab stack.
        _rooms = Future.value(latestRooms);
        if (_selectedId != null &&
            !latestRooms.any((room) => room['id'] == _selectedId)) {
          _selectedId = latestRooms.firstOrNull?['id'] as String?;
        }
      });
    } catch (_) {
      if (mounted && generation == _refreshGeneration) {
        setState(_reload);
      }
      rethrow;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: FutureBuilder<List<Map<String, dynamic>>>(
            key: ValueKey(_refreshGeneration),
            future: _rooms,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return _error('Data kamar gagal dimuat: ${snapshot.error}');
              }
              final allRooms = snapshot.data ?? [];
              final propertySelection = context.watch<OwnerPropertySelection>();
              final selectedPropertyId = propertySelection.propertyId;
              final rooms = selectedPropertyId == null
                  ? allRooms
                  : allRooms
                      .where((room) =>
                          room['listing_id']?.toString() == selectedPropertyId)
                      .toList();
              final shown = rooms.where((room) {
                if (_filter == 'all') return true;
                return room['status'] == _filter;
              }).toList();
              final selected =
                  shown.where((r) => r['id'] == _selectedId).firstOrNull ??
                      shown.firstOrNull;
              if (rooms.isEmpty) {
                return _empty();
              }
              final occupied =
                  rooms.where((room) => room['status'] == 'occupied').length;
              final available =
                  rooms.where((room) => room['status'] == 'available').length;
              final dark = Theme.of(context).brightness == Brightness.dark;

              return Stack(
                children: [
                  Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.s20,
                          AppSpacing.s12,
                          AppSpacing.s20,
                          AppSpacing.s8,
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Data kamar',
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineLarge,
                                  ),
                                  const SizedBox(height: AppSpacing.s4),
                                  Text(
                                    '${propertySelection.propertyName ?? rooms.firstOrNull?['listing_name'] ?? 'Semua kos'} · ${rooms.length} kamar',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                            SizedBox.square(
                              dimension: 48,
                              child: IconButton(
                                tooltip: 'Tambah kamar',
                                onPressed: _addRoom,
                                style: IconButton.styleFrom(
                                  backgroundColor:
                                      Theme.of(context).colorScheme.surface,
                                  side: BorderSide(
                                    color:
                                        Theme.of(context).colorScheme.outline,
                                  ),
                                ),
                                icon: const Icon(Icons.add),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.s20,
                          AppSpacing.s4,
                          AppSpacing.s20,
                          AppSpacing.s8,
                        ),
                        child: Row(
                          children: [
                            _filterChip('all', 'Semua ${rooms.length}'),
                            const SizedBox(width: AppSpacing.s8),
                            _filterChip('occupied', 'Terisi $occupied'),
                            const SizedBox(width: AppSpacing.s8),
                            _filterChip('available', 'Kosong $available'),
                          ],
                        ),
                      ),
                      Expanded(
                        child: RefreshIndicator(
                          onRefresh: _refresh,
                          child: GridView.builder(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.s20,
                              AppSpacing.s8,
                              AppSpacing.s20,
                              AppSpacing.s24,
                            ),
                            gridDelegate:
                                const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 64,
                              crossAxisSpacing: AppSpacing.s8,
                              mainAxisSpacing: AppSpacing.s8,
                              mainAxisExtent: 56,
                            ),
                            itemCount: shown.length,
                            itemBuilder: (context, index) => _roomTile(
                              shown[index],
                              selected: shown[index]['id'] == selected?['id'],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (selected != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.sizeOf(context).height * 0.48,
                        ),
                        child: _roomDetails(selected, dark: dark),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      );

  Widget _filterChip(String value, String label) => ChoiceChip(
        label: Text(label),
        selected: _filter == value,
        onSelected: (_) => setState(() => _filter = value),
      );

  Widget _roomTile(
    Map<String, dynamic> room, {
    required bool selected,
  }) {
    final status = room['status'] as String? ?? 'available';
    final dark = Theme.of(context).brightness == Brightness.dark;
    final isAvailable = status == 'available';
    final background = status == 'maintenance'
        ? (dark ? AppColors.darkWarningBg : AppColors.warningBg)
        : isAvailable
            ? Theme.of(context).colorScheme.surface
            : (dark
                ? AppColors.darkPrimaryContainer
                : AppColors.primaryContainer);
    final foreground = status == 'maintenance'
        ? (dark ? AppColors.darkWarning : AppColors.warning)
        : isAvailable
            ? Theme.of(context).colorScheme.onSurface
            : (dark ? AppColors.darkPrimary : AppColors.primaryDark);
    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        side: BorderSide(
          color: selected
              ? (dark ? AppColors.darkPrimary : AppColors.primary)
              : isAvailable
                  ? (dark ? AppColors.darkBorder : AppColors.border)
                  : (dark
                      ? AppColors.darkBorder
                      : AppColors.roomOccupiedBorder),
          width: selected ? 2 : 1,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _selectedId = room['id'] as String),
        child: Center(
          child: Semantics(
            label: 'Kamar ${room['label']}, ${_statusLabel(status)}',
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  room['label']?.toString() ?? '?',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(color: foreground),
                ),
                Text(
                  _roomShortStatus(status),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: foreground,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _roomDetails(Map<String, dynamic> room, {required bool dark}) {
    final sizeSqm = room['size_sqm'];
    final status = room['status']?.toString() ?? 'available';
    final statusColor = status == 'available'
        ? (dark ? AppColors.darkPrimary : AppColors.primaryDark)
        : status == 'maintenance'
            ? (dark ? AppColors.darkWarning : AppColors.warning)
            : (dark ? AppColors.darkSuccess : AppColors.success);
    final statusBackground = status == 'available'
        ? (dark ? AppColors.darkPrimaryContainer : AppColors.primaryContainer)
        : status == 'maintenance'
            ? (dark ? AppColors.darkWarningBg : AppColors.warningBg)
            : (dark ? AppColors.darkSuccessBg : AppColors.successBg);

    return Material(
      color: Theme.of(context).colorScheme.surface,
      elevation: 8,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.s20,
          AppSpacing.s12,
          AppSpacing.s20,
          AppSpacing.s16,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: dark ? AppColors.darkBorder : AppColors.handle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.s12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${room['label']}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s8,
                    vertical: AppSpacing.s4,
                  ),
                  decoration: BoxDecoration(
                    color: statusBackground,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    _statusLabel(status),
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Aksi kamar',
                  constraints:
                      const BoxConstraints(minWidth: 48, minHeight: 48),
                  onSelected: (action) {
                    if (action == 'delete') _deleteRoom(room);
                    if (action == 'available') _setStatus(room, 'available');
                    if (action == 'maintenance') {
                      _setStatus(room, 'maintenance');
                    }
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                      value: 'available',
                      child: Text('Tandai kosong'),
                    ),
                    PopupMenuItem(
                      value: 'maintenance',
                      child: Text('Tandai perbaikan'),
                    ),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Hapus kamar'),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s8),
            Text.rich(
              TextSpan(
                text: _money.format((room['monthly_price'] as num?) ?? 0),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: dark ? AppColors.darkPrimary : AppColors.primary,
                    ),
                children: [
                  TextSpan(
                    text: ' / bulan',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s4),
            Text(
              'Harian ${_money.format(((room['daily_price'] as num?) ?? (((room['monthly_price'] as num?) ?? 0) / 30)).round())}${sizeSqm == null ? '' : ' · $sizeSqm m²'}',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            if ((room['facilities'] as List?)?.isNotEmpty == true) ...[
              const SizedBox(height: AppSpacing.s8),
              Wrap(
                spacing: AppSpacing.s8,
                runSpacing: AppSpacing.s8,
                children: [
                  for (final facility in room['facilities'] as List)
                    _facilityTag(facility.toString(), dark),
                ],
              ),
            ],
            const SizedBox(height: AppSpacing.s12),
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: OutlinedButton(
                    onPressed: () => _editRoom(room),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s8,
                      ),
                    ),
                    child: const Text('Ubah data'),
                  ),
                ),
                const SizedBox(width: AppSpacing.s8),
                Expanded(
                  flex: 5,
                  child: FilledButton(
                    onPressed: status == 'available'
                        ? widget.onAddOccupant ?? () => _assignOccupant(room)
                        : () => context.go('/pemilik/penghuni'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.s8,
                      ),
                    ),
                    child: Text(status == 'available'
                        ? 'Tambah penghuni'
                        : 'Lihat penghuni'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _facilityTag(String label, bool dark) => DecoratedBox(
        decoration: BoxDecoration(
          color: dark ? AppColors.darkBackground : AppColors.background,
          border: Border.all(
            color: dark ? AppColors.darkBorder : AppColors.border,
          ),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s8,
            vertical: AppSpacing.s4,
          ),
          child: Text(label, style: Theme.of(context).textTheme.labelSmall),
        ),
      );

  String _statusLabel(String status) => switch (status) {
        'occupied' => 'Terisi',
        'maintenance' => 'Perbaikan',
        _ => 'Kosong',
      };

  String _roomShortStatus(String status) => switch (status) {
        'occupied' => 'Terisi',
        'maintenance' => 'Servis',
        _ => 'Kosong',
      };

  Widget _empty() => Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.bed_outlined, size: 48, color: AppColors.primary),
            const SizedBox(height: AppSpacing.s12),
            const Text(
                'Belum ada kamar. Tambahkan kamar pertama untuk mulai mengelola kos.'),
            const SizedBox(height: AppSpacing.s16),
            FilledButton.icon(
                onPressed: _addRoom,
                icon: const Icon(Icons.add),
                label: const Text('Tambah kamar')),
          ]),
        ),
      );

  Widget _error(String message) => Center(
        child: Padding(
            padding: const EdgeInsets.all(AppSpacing.s24),
            child: SelectableText(message)),
      );

  Future<void> _addRoom() async {
    final label = TextEditingController();
    final price = TextEditingController();
    final dailyPrice = TextEditingController();
    final size = TextEditingController();
    try {
      final properties = await _repository.listOwnerProperties();
      if (!mounted) {
        label.dispose();
        price.dispose();
        dailyPrice.dispose();
        size.dispose();
        return;
      }
      if (properties.isEmpty) {
        label.dispose();
        price.dispose();
        dailyPrice.dispose();
        size.dispose();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Tambahkan profil kos terlebih dahulu.')),
        );
        return;
      }
      final selection = context.read<OwnerPropertySelection>();
      selection.selectFirstAvailable(properties);
      final listingId = selection.propertyId!;
      final facilities = <String>{};
      String? errorText;
      final values = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (dialog, setDialog) => Dialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(dialog).height - 56),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 16, 12),
                  child: Row(children: [
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('Tambah kamar',
                              style: Theme.of(dialog)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 6),
                          DecoratedBox(
                            decoration: BoxDecoration(
                                color: Theme.of(dialog)
                                    .colorScheme
                                    .primaryContainer,
                                borderRadius: BorderRadius.circular(999)),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              child: Text(
                                  '⌂  Kos aktif: ${selection.propertyName ?? 'Kos'}',
                                  style: Theme.of(dialog)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                          color: Theme.of(dialog)
                                              .colorScheme
                                              .onPrimaryContainer,
                                          fontWeight: FontWeight.w600)),
                            ),
                          ),
                        ])),
                    IconButton.filledTonal(
                        onPressed: () => Navigator.pop(dialog),
                        icon: const Icon(Icons.close),
                        tooltip: 'Tutup'),
                  ]),
                ),
                Divider(height: 1, color: Theme.of(dialog).dividerColor),
                Flexible(
                    child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextField(
                        controller: label,
                        decoration: const InputDecoration(
                            labelText: 'Nomor/nama kamar',
                            hintText: 'Contoh: 05 atau Melati')),
                    const SizedBox(height: 14),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                              child: TextField(
                                  controller: price,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                      labelText: 'Harga per bulan',
                                      prefixText: 'Rp '))),
                          const SizedBox(width: 12),
                          Expanded(
                              child: TextField(
                                  controller: dailyPrice,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                      labelText: 'Harga per hari (opsional)',
                                      prefixText: 'Rp '))),
                        ]),
                    const SizedBox(height: 14),
                    TextField(
                      controller: size,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Ukuran kamar (m², opsional)',
                      ),
                    ),
                    const SizedBox(height: 14),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.s8),
                        child: Text(
                          'Fasilitas kamar',
                          style: Theme.of(dialog).textTheme.titleSmall,
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: AppSpacing.s8,
                      children: [
                        for (final facility in [
                          'AC',
                          'Kamar mandi dalam',
                          'Kasur',
                          'Lemari',
                        ])
                          FilterChip(
                            label: Text(facility),
                            selected: facilities.contains(facility),
                            onSelected: (selected) => setDialog(() {
                              if (selected) {
                                facilities.add(facility);
                              } else {
                                facilities.remove(facility);
                              }
                            }),
                          ),
                      ],
                    ),
                    if (errorText != null)
                      Text(errorText!,
                          style: TextStyle(
                              color: Theme.of(dialog).colorScheme.error)),
                  ]),
                )),
                Divider(height: 1, color: Theme.of(dialog).dividerColor),
                Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                    child: Row(children: [
                      Expanded(
                          child: OutlinedButton(
                              onPressed: () => Navigator.pop(dialog),
                              child: const Text('Batal'))),
                      const SizedBox(width: 10),
                      Expanded(
                          flex: 2,
                          child: FilledButton(
                            onPressed: () {
                              final amount = int.tryParse(price.text);
                              final dailyAmount = int.tryParse(dailyPrice.text);
                              final sizeAmount = double.tryParse(
                                  size.text.replaceAll(',', '.'));
                              if (label.text.trim().isNotEmpty &&
                                  amount != null &&
                                  amount > 0 &&
                                  (dailyPrice.text.trim().isEmpty ||
                                      dailyAmount != null &&
                                          dailyAmount >= 0) &&
                                  (size.text.trim().isEmpty ||
                                      sizeAmount != null && sizeAmount > 0)) {
                                Navigator.pop(dialog, {
                                  'listingId': listingId,
                                  'label': label.text.trim(),
                                  'monthlyPrice': amount,
                                  'dailyPrice': dailyAmount,
                                  'sizeSqm': sizeAmount,
                                  'facilities': facilities.toList(),
                                });
                              } else {
                                setDialog(() => errorText =
                                    'Isi nama kamar dan harga yang valid.');
                              }
                            },
                            child: const Text('Simpan'),
                          )),
                    ])),
              ]),
            ),
          ),
        ),
      );
      if (values == null || !mounted) {
        label.dispose();
        price.dispose();
        dailyPrice.dispose();
        size.dispose();
        return;
      }
      await _repository.createRoom(
        propertyId: values['listingId'] as String,
        label: values['label'] as String,
        monthlyPrice: values['monthlyPrice'] as int,
        dailyPrice: values['dailyPrice'] as int?,
        sizeSqm: values['sizeSqm'] as double?,
        facilities: List<String>.from(values['facilities'] as List),
      );
      if (mounted) {
        try {
          await _refreshRooms();
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Kamar berhasil ditambahkan.')),
            );
          }
        } catch (refreshError) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Kamar sudah tersimpan, tetapi daftar gagal dimuat. Tarik layar untuk memuat ulang. ($refreshError)',
                ),
              ),
            );
          }
        }
      }
      label.dispose();
      price.dispose();
      dailyPrice.dispose();
      size.dispose();
    } catch (error) {
      label.dispose();
      price.dispose();
      dailyPrice.dispose();
      size.dispose();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Kamar gagal disimpan: $error')));
      }
    }
  }

  Future<void> _setStatus(Map<String, dynamic> room, String status) async {
    try {
      if (status == 'available') {
        await _repository.releaseOwnerRoom(room['id'] as String);
      } else {
        await _repository.updateRoom(
          id: room['id'] as String,
          label: room['label'] as String,
          monthlyPrice: (room['monthly_price'] as num).toInt(),
          dailyPrice: (room['daily_price'] as num?)?.toInt(),
          status: status,
        );
      }
      await _refreshRooms();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Status gagal diubah: $error')));
      }
    }
  }

  Future<void> _assignOccupant(Map<String, dynamic> room) async {
    try {
      final occupants = await _repository.listOwnerOccupants();
      if (!mounted) return;
      final candidates = occupants
          .where((booking) =>
              booking['status'] == 'accepted' &&
              booking['room_id'] == null &&
              booking['listing_id'] == room['listing_id'])
          .toList();
      if (candidates.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Belum ada booking diterima yang bisa ditempatkan. Periksa Booking Masuk terlebih dahulu.',
            ),
          ),
        );
        context.go('/pemilik/booking');
        return;
      }

      var bookingId = candidates.first['id'] as String;
      DateTime? moveOut;
      final assignment =
          await showDialog<({String bookingId, DateTime? moveOut})>(
        context: context,
        builder: (dialog) => StatefulBuilder(
          builder: (dialog, setDialog) => AlertDialog(
            title: const Text('Tambah penghuni'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Pilih booking untuk kamar ${room['label']}.'),
                  const SizedBox(height: AppSpacing.s12),
                  DropdownButtonFormField<String>(
                    initialValue: bookingId,
                    isExpanded: true,
                    decoration:
                        const InputDecoration(labelText: 'Nama penghuni'),
                    items: candidates
                        .map(
                          (booking) => DropdownMenuItem<String>(
                            value: booking['id'] as String,
                            child: Text(
                              booking['customer_name']?.toString() ??
                                  'Penghuni',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialog(() {
                          bookingId = value;
                          moveOut = null;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: AppSpacing.s8),
                  TextButton.icon(
                    onPressed: () async {
                      final selectedBooking = candidates.firstWhere(
                        (booking) => booking['id'] == bookingId,
                      );
                      final moveIn = DateTime.tryParse(
                        selectedBooking['move_in']?.toString() ?? '',
                      );
                      final today = DateUtils.dateOnly(DateTime.now());
                      final firstDate = moveIn != null && moveIn.isAfter(today)
                          ? DateUtils.dateOnly(moveIn)
                          : today;
                      final date = await showDatePicker(
                        context: dialog,
                        initialDate:
                            moveOut ?? firstDate.add(const Duration(days: 365)),
                        firstDate: firstDate,
                        lastDate:
                            DateTime.now().add(const Duration(days: 1825)),
                      );
                      if (date != null) {
                        setDialog(() => moveOut = date);
                      }
                    },
                    icon: const Icon(Icons.event_outlined),
                    label: Text(
                      moveOut == null
                          ? 'Atur tanggal keluar (opsional)'
                          : 'Keluar ${DateFormat('d MMM yyyy', 'id_ID').format(moveOut!)}',
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialog),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(
                  dialog,
                  (bookingId: bookingId, moveOut: moveOut),
                ),
                child: const Text('Simpan penghuni'),
              ),
            ],
          ),
        ),
      );
      if (assignment == null || !mounted) return;

      await _repository.assignOwnerBookingToRoom(
        bookingId: assignment.bookingId,
        roomId: room['id'] as String,
        moveOut: assignment.moveOut,
      );
      if (!mounted) return;
      await _refreshRooms();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Penghuni berhasil ditambahkan.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Penghuni gagal ditambahkan: $error')),
      );
    }
  }

  Future<void> _editRoom(Map<String, dynamic> room) async {
    final label = TextEditingController(text: '${room['label']}');
    final price = TextEditingController(text: '${room['monthly_price']}');
    final dailyPrice = TextEditingController(
      text: room['daily_price']?.toString() ?? '',
    );
    final size = TextEditingController(
      text: room['size_sqm']?.toString() ?? '',
    );
    const facilityOptions = ['AC', 'Kamar mandi dalam', 'Kasur', 'Lemari'];
    final selectedFacilities = ((room['facilities'] as List?) ?? const [])
        .map((item) => item.toString())
        .toSet();
    String? formError;
    final values = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (dialog, setDialog) => Dialog(
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 28),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(dialog).height - 56),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 16, 12),
                child: Row(children: [
                  Expanded(
                      child: Text('Edit kamar',
                          style: Theme.of(dialog)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w700))),
                  IconButton.filledTonal(
                      onPressed: () => Navigator.pop(dialog),
                      icon: const Icon(Icons.close),
                      tooltip: 'Tutup'),
                ]),
              ),
              Divider(height: 1, color: Theme.of(dialog).dividerColor),
              Flexible(
                  child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                    controller: label,
                    decoration: const InputDecoration(labelText: 'Nama kamar'),
                  ),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                        child: TextField(
                      controller: price,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Harga per bulan', prefixText: 'Rp '),
                    )),
                    const SizedBox(width: 12),
                    Expanded(
                        child: TextField(
                      controller: dailyPrice,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Harga per hari (opsional)',
                        prefixText: 'Rp ',
                      ),
                    )),
                  ]),
                  const SizedBox(height: 14),
                  TextField(
                    controller: size,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Ukuran kamar (m², opsional)',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(top: AppSpacing.s8),
                      child: Text(
                        'Fasilitas kamar',
                        style: Theme.of(dialog).textTheme.titleSmall,
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: AppSpacing.s8,
                    children: [
                      for (final facility in facilityOptions)
                        FilterChip(
                          label: Text(facility),
                          selected: selectedFacilities.contains(facility),
                          onSelected: (selected) => setDialog(() {
                            if (selected) {
                              selectedFacilities.add(facility);
                            } else {
                              selectedFacilities.remove(facility);
                            }
                          }),
                        ),
                    ],
                  ),
                  if (formError != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formError!,
                        style: TextStyle(
                          color: Theme.of(dialog).colorScheme.error,
                        ),
                      ),
                    ),
                ]),
              )),
              Divider(height: 1, color: Theme.of(dialog).dividerColor),
              Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                  child: Row(children: [
                    Expanded(
                        child: OutlinedButton(
                      onPressed: () => Navigator.pop(dialog),
                      child: const Text('Batal'),
                    )),
                    const SizedBox(width: 10),
                    Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: () {
                            final amount = int.tryParse(price.text);
                            final dailyAmount = int.tryParse(dailyPrice.text);
                            final sizeAmount = double.tryParse(
                              size.text.trim().replaceAll(',', '.'),
                            );
                            if (label.text.trim().isNotEmpty &&
                                amount != null &&
                                amount > 0 &&
                                (dailyPrice.text.trim().isEmpty ||
                                    dailyAmount != null && dailyAmount >= 0) &&
                                (size.text.trim().isEmpty ||
                                    sizeAmount != null && sizeAmount > 0)) {
                              Navigator.pop(dialog, {
                                'label': label.text.trim(),
                                'monthlyPrice': amount,
                                'dailyPrice': dailyAmount,
                                'sizeSqm': sizeAmount,
                                'facilities': selectedFacilities.toList(),
                              });
                            } else {
                              setDialog(() => formError =
                                  'Periksa nama kamar, harga, ukuran, dan harga harian.');
                            }
                          },
                          child: const Text('Simpan perubahan'),
                        )),
                  ])),
            ]),
          ),
        ),
      ),
    );
    if (values == null || !mounted) {
      label.dispose();
      price.dispose();
      dailyPrice.dispose();
      size.dispose();
      return;
    }
    try {
      await _repository.updateRoom(
        id: room['id'] as String,
        label: values['label'] as String,
        monthlyPrice: values['monthlyPrice'] as int,
        dailyPrice: values['dailyPrice'] as int?,
        sizeSqm: values['sizeSqm'] as double?,
        facilities: List<String>.from(values['facilities'] as List),
        status: room['status'] as String,
      );
      await _refreshRooms();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data kamar berhasil diperbarui.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Data kamar gagal diperbarui: $error')),
        );
      }
    } finally {
      label.dispose();
      price.dispose();
      dailyPrice.dispose();
      size.dispose();
    }
  }

  Future<void> _deleteRoom(Map<String, dynamic> room) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Hapus kamar?'),
        content: Text('Kamar ${room['label']} akan dihapus.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final roomId = room['id'] as String;
    try {
      // Keep a local snapshot so the deleted tile and details disappear in
      // the same frame, instead of waiting for navigation or another refresh.
      final currentRooms = await _rooms;
      await _repository.deleteRoom(roomId);
      if (!mounted) return;
      final remainingRooms = currentRooms
          .where((item) => item['id'] != roomId)
          .toList(growable: false);
      setState(() {
        if (_selectedId == roomId) {
          _selectedId = remainingRooms.firstOrNull?['id'] as String?;
        }
        _rooms = Future.value(remainingRooms);
      });
      await _refreshRooms();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kamar berhasil dihapus.')),
      );
    } catch (error) {
      if (!mounted) return;
      // Re-fetch in case the server completed the delete but the response was
      // interrupted. Use the server state to decide whether it really failed.
      try {
        final latestRooms = await _repository.listOwnerRooms();
        if (!mounted) return;
        final wasDeleted = !latestRooms.any((item) => item['id'] == roomId);
        setState(() {
          _rooms = Future.value(latestRooms);
          if (_selectedId == roomId) {
            _selectedId = latestRooms.firstOrNull?['id'] as String?;
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              wasDeleted
                  ? 'Kamar berhasil dihapus.'
                  : 'Kamar gagal dihapus: $error',
            ),
          ),
        );
        return;
      } catch (_) {
        setState(_reload);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Kamar gagal dihapus: $error'),
        ),
      );
    }
  }
}
