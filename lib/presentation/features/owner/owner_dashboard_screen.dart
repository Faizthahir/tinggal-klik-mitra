import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/repositories/owner_repository.dart';
import '../../../domain/providers/owner_property_selection.dart';

class OwnerDashboardScreen extends StatefulWidget {
  const OwnerDashboardScreen({super.key});

  @override
  State<OwnerDashboardScreen> createState() => _OwnerDashboardScreenState();
}

class _OwnerDashboardScreenState extends State<OwnerDashboardScreen> {
  late Future<_DashboardData> _data;
  _DashboardData? _loaded;
  String? _selectedPropertyId;

  String get _propertyId =>
      _selectedPropertyId ??
      _loaded?.properties.firstOrNull?['id']?.toString() ??
      '';

  Map<String, dynamic>? get _property => _loaded?.properties
      .where((row) => row['id']?.toString() == _propertyId)
      .firstOrNull;

  String get _propertyName => _property?['name']?.toString() ?? 'Belum ada kos';

  static const _monthNames = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  List<DateTime> get _months {
    final now = DateTime.now();
    return List.generate(
        6, (index) => DateTime(now.year, now.month - 5 + index));
  }

  List<Map<String, dynamic>> get _rooms => _loaded!.rooms
      .where((room) => room['listing_id']?.toString() == _propertyId)
      .toList();

  List<Map<String, dynamic>> get _invoices => _loaded!.invoices
      .where((invoice) => invoice['listing_id']?.toString() == _propertyId)
      .toList();

  List<Map<String, dynamic>> get _bookings => _loaded!.bookings
      .where((booking) => booking['listing_id']?.toString() == _propertyId)
      .toList();

  int get _occupiedRooms =>
      _rooms.where((room) => room['status'] == 'occupied').length;

  int get _availableRooms =>
      _rooms.where((room) => room['status'] == 'available').length;

  int get _reservedRooms =>
      _bookings.where((booking) => booking['status'] == 'accepted').length;

  int get _pendingBookings =>
      _bookings.where((booking) => booking['status'] == 'pending').length;

  List<Map<String, dynamic>> get _overdueInvoices {
    final today = DateUtils.dateOnly(DateTime.now());
    return _invoices.where((invoice) {
      final due = DateTime.tryParse(invoice['due_at']?.toString() ?? '');
      return invoice['status'] == 'unpaid' &&
          due != null &&
          DateUtils.dateOnly(due).isBefore(today);
    }).toList();
  }

  int get _overdueAmount => _overdueInvoices.fold<int>(0, (sum, invoice) {
        final amount = (invoice['amount'] as num?)?.toInt() ?? 0;
        final lateFee = (invoice['late_fee'] as num?)?.toInt() ?? 0;
        final paid = (invoice['paid_amount'] as num?)?.toInt() ?? 0;
        return sum + amount + lateFee - paid;
      });

  List<int> get _monthlyIncome => _months.map(_incomeForMonth).toList();

  int _incomeForMonth(DateTime month) => _invoices.where((invoice) {
        final created =
            DateTime.tryParse(invoice['created_at']?.toString() ?? '');
        return invoice['status'] == 'paid' &&
            created != null &&
            created.year == month.year &&
            created.month == month.month;
      }).fold<int>(0, (sum, invoice) {
        final recorded = (invoice['paid_amount'] as num?)?.toInt() ?? 0;
        final billed = (invoice['amount'] as num?)?.toInt() ?? 0;
        final lateFee = (invoice['late_fee'] as num?)?.toInt() ?? 0;
        return sum + (recorded > 0 ? recorded : billed + lateFee);
      });

  int get _totalRooms => _rooms.length;

  int get _occupancyPercent =>
      _totalRooms == 0 ? 0 : (_occupiedRooms * 100 / _totalRooms).round();

  String get _verificationStatus {
    if (_loaded!.ownerVerified) return 'approved';
    return _loaded!.verificationRecord?['status']?.toString() ??
        'not_submitted';
  }

  Future<_DashboardData> _fetchData() async {
    final owner = context.read<OwnerRepository>();
    final bookings = context.read<BookingRepository>();
    final propertySelection = context.read<OwnerPropertySelection>();
    final verificationRecord = owner.ownerVerificationRecord().then(
          (record) => record,
          onError: (Object _) => null,
        );
    final results = await Future.wait<dynamic>([
      owner.listOwnerProperties(),
      owner.listOwnerRooms(),
      owner.listOwnerInvoices(),
      bookings.listOwnerBookings(),
      owner.ownerVerified(),
      verificationRecord,
    ]);
    propertySelection.selectFirstAvailable(
      results[0] as List<Map<String, dynamic>>,
    );
    return _DashboardData(
      properties: results[0] as List<Map<String, dynamic>>,
      rooms: results[1] as List<Map<String, dynamic>>,
      invoices: results[2] as List<Map<String, dynamic>>,
      bookings: results[3] as List<Map<String, dynamic>>,
      ownerVerified: results[4] as bool,
      verificationRecord: results[5] as Map<String, dynamic>?,
    );
  }

  Future<void> _refresh() async {
    final next = _fetchData();
    setState(() => _data = next);
    await next;
  }

  @override
  void initState() {
    super.initState();
    _data = _fetchData();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<_DashboardData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: SafeArea(child: Center(child: CircularProgressIndicator())),
            );
          }
          if (snapshot.hasError) {
            return Scaffold(
              body: SafeArea(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.s20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.cloud_off_outlined, size: 40),
                        const SizedBox(height: AppSpacing.s12),
                        Text(
                          'Dashboard gagal dimuat',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: AppSpacing.s8),
                        Text(
                          snapshot.error.toString(),
                          textAlign: TextAlign.center,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                        ),
                        const SizedBox(height: AppSpacing.s16),
                        FilledButton.icon(
                          onPressed: _refresh,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Coba lagi'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }

          _loaded = snapshot.data!;
          _selectedPropertyId ??=
              context.read<OwnerPropertySelection>().propertyId;
          return _dashboard(context);
        },
      );

  Widget _dashboard(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s20,
                  AppSpacing.s12,
                  AppSpacing.s20,
                  AppSpacing.s24,
                ),
                children: [
                  _topBar(context),
                  const SizedBox(height: AppSpacing.s12),
                  _incomeCard(context),
                  const SizedBox(height: AppSpacing.s12),
                  _quickStats(context),
                  const SizedBox(height: AppSpacing.s12),
                  _actionCard(context),
                  const SizedBox(height: AppSpacing.s12),
                  _revenueCard(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context) => Row(
        children: [
          Expanded(
            child: PopupMenuButton<String>(
              tooltip: 'Pilih kos',
              onSelected: (value) {
                if (value == '__add_property__') {
                  context.push('/pemilik/profil-kos');
                } else {
                  final property = _loaded!.properties.firstWhere(
                    (row) => row['id'].toString() == value,
                  );
                  context.read<OwnerPropertySelection>().select(
                        id: value,
                        name: property['name']?.toString() ?? 'Kos tanpa nama',
                      );
                  setState(() => _selectedPropertyId = value);
                }
              },
              itemBuilder: (context) => [
                ..._loaded!.properties.map(
                  (property) => PopupMenuItem<String>(
                    value: property['id'].toString(),
                    child: Text(
                      property['name']?.toString() ?? 'Kos tanpa nama',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (_loaded!.properties.isEmpty)
                  const PopupMenuItem<String>(
                    value: '__add_property__',
                    child: Text('Tambah profil kos'),
                  ),
              ],
              child: Row(
                children: [
                  Flexible(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kos saya',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                        ),
                        Text(
                          _propertyName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.s4),
                  const Icon(Icons.keyboard_arrow_down, size: 20),
                ],
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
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
              icon: Badge(
                isLabelVisible: _pendingBookings > 0,
                label: Text('$_pendingBookings'),
                child: const Icon(Icons.notifications_none_outlined),
              ),
            ),
          ),
        ],
      );

  Widget _incomeCard(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final current = _monthlyIncome.last;
    final previous = _monthlyIncome.length > 1 ? _monthlyIncome[4] : 0;
    final change = previous == 0
        ? null
        : ((current - previous).abs() * 100 / previous).round();
    final total = _totalRooms;
    final occupancy = total == 0 ? 0.0 : _occupiedRooms / total;
    final tint =
        dark ? AppColors.darkTextSecondary : AppColors.primaryContainer;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.s16),
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSurface : AppColors.primary,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: dark ? AppColors.darkBorder : AppColors.primary,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pemasukan bulan ini',
                      style: theme.textTheme.bodyMedium?.copyWith(color: tint),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      _currencyCompact(current),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.displayLarge?.copyWith(
                        color: dark
                            ? AppColors.darkTextPrimary
                            : AppColors.surface,
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.s4),
                    Text(
                      change == null
                          ? 'Belum ada pembanding bulan lalu'
                          : '${current >= previous ? 'Naik' : 'Turun'} $change% dari bulan lalu',
                      style: theme.textTheme.bodySmall?.copyWith(color: tint),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$_occupancyPercent%',
                    style: theme.textTheme.headlineMedium?.copyWith(
                      color:
                          dark ? AppColors.darkTextPrimary : AppColors.surface,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'okupansi',
                    style: theme.textTheme.bodySmall?.copyWith(color: tint),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.s12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              minHeight: 8,
              value: occupancy.clamp(0.0, 1.0),
              backgroundColor:
                  dark ? AppColors.darkBorder : AppColors.primaryDark,
              valueColor: AlwaysStoppedAnimation<Color>(
                dark ? AppColors.darkPrimary : AppColors.primaryContainer,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.s8),
          Text(
            '$_occupiedRooms dari $_totalRooms kamar terisi',
            style: theme.textTheme.bodySmall?.copyWith(color: tint),
          ),
        ],
      ),
    );
  }

  Widget _quickStats(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _QuickStatCard(
              title: 'Kosong',
              value: '$_availableRooms',
              subtitle: '$_reservedRooms sudah dipesan',
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: _QuickStatCard(
              title: 'Booking',
              value: '$_pendingBookings',
              subtitle: 'menunggu',
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: _QuickStatCard(
              title: 'Terlambat',
              value: '${_overdueInvoices.length}',
              subtitle: _currencyCompact(_overdueAmount),
              color: _overdueInvoices.isEmpty
                  ? Theme.of(context).colorScheme.onSurface
                  : Theme.of(context).colorScheme.error,
            ),
          ),
        ],
      );

  Widget _actionCard(BuildContext context) {
    final status = _verificationStatus;
    final isVerified = status == 'approved';
    final verificationTitle = status == 'pending' || status == 'submitted'
        ? 'Dokumen sedang ditinjau'
        : status == 'rejected'
            ? 'Dokumen perlu diperbaiki'
            : isVerified
                ? 'Akun mitra terverifikasi'
                : 'Kos tayang setelah disetujui';

    return Card(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.s12,
              AppSpacing.s12,
              AppSpacing.s12,
              AppSpacing.s4,
            ),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Perlu tindakan',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
          ),
          _ActionRow(
            title: _pendingBookings == 0
                ? 'Tidak ada booking masuk'
                : '$_pendingBookings booking masuk',
            subtitle: _pendingBookings == 0
                ? 'Semua permintaan sudah ditangani'
                : 'Konfirmasi permintaan booking',
            badge: _pendingBookings == 0 ? 'Aman' : 'Menunggu',
            variant: _pendingBookings == 0
                ? _BadgeVariant.success
                : _BadgeVariant.warning,
            onTap: () => context.push('/pemilik/booking'),
          ),
          const _ActionDivider(),
          _ActionRow(
            title: _overdueInvoices.isEmpty
                ? 'Tidak ada tagihan terlambat'
                : '${_overdueInvoices.length} tagihan terlambat',
            subtitle: _overdueInvoices.isEmpty
                ? 'Pembayaran penghuni aman'
                : 'Total tertunggak ${_currencyCompact(_overdueAmount)}',
            badge: _overdueInvoices.isEmpty ? 'Aman' : 'Terlambat',
            variant: _overdueInvoices.isEmpty
                ? _BadgeVariant.success
                : _BadgeVariant.error,
            onTap: () => context.push('/pemilik/tagihan'),
          ),
          const _ActionDivider(),
          _ActionRow(
            title: 'Verifikasi mitra',
            subtitle: verificationTitle,
            badge: isVerified
                ? 'Selesai'
                : status == 'pending' || status == 'submitted'
                    ? 'Diproses'
                    : status == 'rejected'
                        ? 'Perbaiki'
                        : 'Belum',
            variant: isVerified
                ? _BadgeVariant.success
                : status == 'rejected'
                    ? _BadgeVariant.error
                    : _BadgeVariant.primary,
            onTap: () => context.push('/pemilik/verifikasi'),
          ),
          const _ActionDivider(),
          _ActionRow(
            title: 'Metode pembayaran & bukti',
            subtitle: 'Atur tujuan pembayaran dan tinjau bukti masuk',
            badge: 'Buka',
            variant: _BadgeVariant.primary,
            onTap: () => context.push('/pemilik/rekening'),
          ),
        ],
      ),
    );
  }

  Widget _revenueCard(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final revenue = _monthlyIncome;
    final maxIncome =
        revenue.fold<int>(0, (max, value) => value > max ? value : max);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s12),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Pendapatan 6 bulan',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                TextButton(
                  onPressed: () => context.push('/pemilik/keuangan'),
                  child: const Text('Laporan'),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s8),
            AspectRatio(
              aspectRatio: 2.35,
              child: BarChart(
                BarChartData(
                  maxY: maxIncome == 0 ? 1 : maxIncome * 1.25,
                  minY: 0,
                  alignment: BarChartAlignment.spaceAround,
                  barGroups: [
                    for (var index = 0; index < revenue.length; index++)
                      BarChartGroupData(
                        x: index,
                        barRods: [
                          BarChartRodData(
                            toY: revenue[index].toDouble(),
                            width: 24,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                            color: index == revenue.length - 1
                                ? (dark
                                    ? AppColors.darkPrimary
                                    : AppColors.primary)
                                : (dark
                                    ? AppColors.darkSurfaceHigh
                                    : AppColors.primaryContainer),
                          ),
                        ],
                      ),
                  ],
                  gridData: const FlGridData(show: false),
                  borderData: FlBorderData(show: false),
                  barTouchData: BarTouchData(enabled: false),
                  titlesData: FlTitlesData(
                    leftTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    topTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        getTitlesWidget: (value, _) {
                          final index = value.toInt();
                          if (index < 0 || index >= revenue.length) {
                            return const SizedBox.shrink();
                          }
                          return Text(
                            _chartAmount(revenue[index]),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          );
                        },
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 20,
                        getTitlesWidget: (value, _) {
                          final index = value.toInt();
                          if (index < 0 || index >= _months.length) {
                            return const SizedBox.shrink();
                          }
                          return Text(
                            _monthNames[_months[index].month - 1],
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _currencyCompact(int amount) {
    if (amount >= 1000000) {
      return 'Rp ${(amount / 1000000).toStringAsFixed(2).replaceAll('.', ',')} jt';
    }
    if (amount >= 1000) {
      return 'Rp ${(amount / 1000).toStringAsFixed(0)} rb';
    }
    return 'Rp $amount';
  }

  String _chartAmount(int amount) => amount == 0
      ? '0'
      : (amount / 1000000).toStringAsFixed(1).replaceAll('.', ',');
}

class _DashboardData {
  const _DashboardData({
    required this.ownerVerified,
    required this.verificationRecord,
    required this.properties,
    required this.rooms,
    required this.invoices,
    required this.bookings,
  });

  final bool ownerVerified;
  final Map<String, dynamic>? verificationRecord;
  final List<Map<String, dynamic>> properties;
  final List<Map<String, dynamic>> rooms;
  final List<Map<String, dynamic>> invoices;
  final List<Map<String, dynamic>> bookings;
}

class _QuickStatCard extends StatelessWidget {
  const _QuickStatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.color,
  });

  final String title;
  final String value;
  final String subtitle;
  final Color color;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: AppSpacing.s4),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      );
}

enum _BadgeVariant { success, warning, error, primary }

class _ActionRow extends StatelessWidget {
  const _ActionRow({
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.variant,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String badge;
  final _BadgeVariant variant;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final palette = switch (variant) {
      _BadgeVariant.success => (
          theme.brightness == Brightness.dark
              ? AppColors.darkSuccessBg
              : AppColors.successBg,
          theme.brightness == Brightness.dark
              ? AppColors.darkSuccess
              : AppColors.success,
        ),
      _BadgeVariant.warning => (
          theme.brightness == Brightness.dark
              ? AppColors.darkWarningBg
              : AppColors.warningBg,
          theme.brightness == Brightness.dark
              ? AppColors.darkWarning
              : AppColors.warning,
        ),
      _BadgeVariant.error => (
          theme.brightness == Brightness.dark
              ? AppColors.darkErrorBg
              : AppColors.errorBg,
          theme.brightness == Brightness.dark
              ? AppColors.darkError
              : AppColors.error,
        ),
      _BadgeVariant.primary => (
          theme.brightness == Brightness.dark
              ? AppColors.darkPrimaryContainer
              : AppColors.primaryContainer,
          theme.brightness == Brightness.dark
              ? AppColors.darkPrimary
              : AppColors.primaryDark,
        ),
    };

    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.s12,
            vertical: AppSpacing.s8,
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.s8,
                  vertical: AppSpacing.s4,
                ),
                decoration: BoxDecoration(
                  color: palette.$1,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badge,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: palette.$2,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.s4),
              Icon(
                Icons.chevron_right,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionDivider extends StatelessWidget {
  const _ActionDivider();

  @override
  Widget build(BuildContext context) => Divider(
        height: 1,
        thickness: 1,
        indent: AppSpacing.s12,
        endIndent: AppSpacing.s12,
        color: Theme.of(context).colorScheme.outline,
      );
}
