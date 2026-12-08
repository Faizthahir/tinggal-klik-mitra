import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/repositories/owner_repository.dart';
import '../../../domain/providers/auth_provider.dart';
import 'owner_location_picker.dart';

class OwnerToolsScreen extends StatefulWidget {
  const OwnerToolsScreen({super.key, this.profileOnly = false});

  final bool profileOnly;

  @override
  State<OwnerToolsScreen> createState() => _OwnerToolsScreenState();
}

enum _DeleteDialogKind { confirmation, occupied }

class _OwnerToolsScreenState extends State<OwnerToolsScreen> {
  late Future<Map<String, int>> _summary;
  late Future<List<Map<String, dynamic>>> _invoices;
  late Future<List<Map<String, dynamic>>> _properties;
  late Future<bool> _verification;
  RealtimeChannel? _channel;
  _DeleteDialogKind? _deleteDialogKind;
  String _deleteDialogPropertyName = '';
  List<Map<String, dynamic>> _deleteDialogOccupants = [];
  Completer<bool?>? _deleteDialogCompleter;
  final _deleteConfirmationController = TextEditingController();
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
    _subscribeToChanges();
    if (widget.profileOnly) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _showVerificationNotice());
    }
  }

  Future<void> _showVerificationNotice() async {
    try {
      if (await _verification || !mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Akun belum terverifikasi'),
          content: const Text(
            'Anda tetap dapat mengelola profil kos. Profil baru atau perubahan akan menunggu moderasi.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Mengerti'),
            ),
          ],
        ),
      );
    } catch (_) {
      // The profile page shows its own error state if verification cannot load.
    }
  }

  void _subscribeToChanges() {
    if (AppConfig.useMockData) return;
    final client = Supabase.instance.client;
    final userId = client.auth.currentUser?.id;
    if (userId == null) return;
    _channel = client
        .channel('mitra-dashboard-$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'kos_listings',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'owner_id',
            value: userId,
          ),
          callback: (_) => _reloadFromRealtime(),
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'kos_rooms',
          callback: (_) => _reloadFromRealtime(),
        )
        .subscribe();
  }

  void _reloadFromRealtime() {
    if (mounted) setState(_reload);
  }

  @override
  void dispose() {
    _deleteConfirmationController.dispose();
    final channel = _channel;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    super.dispose();
  }

  void _reload() {
    _summary = _repository.dashboardSummary();
    _invoices = _repository.listOwnerInvoices();
    _properties = _repository.listOwnerProperties();
    _verification = _repository.ownerVerified();
  }

  Future<void> _refresh() async {
    setState(_reload);
    try {
      await Future.wait([_summary, _invoices, _properties, _verification]);
    } catch (_) {
      // Each section renders its own Supabase error state.
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.profileOnly ? 'Profil kos' : 'Dashboard'),
          actions: [
            IconButton(
              tooltip: 'Muat ulang data',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
            ),
            PopupMenuButton<String>(
              tooltip: 'Akun mitra',
              onSelected: (value) {
                if (value == 'logout') _logout();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'logout',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.logout),
                    title: Text('Keluar'),
                  ),
                ),
              ],
            ),
          ],
        ),
        body: Stack(
          children: [
            Positioned.fill(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(20),
                  children: widget.profileOnly
                      ? [_profilePropertySection()]
                      : [
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              'Halo, ${context.watch<AuthProvider>().user?.fullName ?? 'Mitra'}',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          const Card(
                            child: ListTile(
                              leading: Icon(
                                AppConfig.useMockData
                                    ? Icons.science_outlined
                                    : Icons.cloud_done,
                              ),
                              title: Text(
                                AppConfig.useMockData
                                    ? 'Mode demo aktif'
                                    : 'Terhubung ke Supabase Tinggal Klik Kos',
                              ),
                              subtitle: Text(
                                AppConfig.useMockData
                                    ? 'Aksi disimpan sebagai data contoh di perangkat.'
                                    : 'Kos dan kamar ditampilkan dari akun mitra yang sedang masuk.',
                              ),
                            ),
                          ),
                          Text('Ringkasan mitra',
                              style: Theme.of(context).textTheme.headlineSmall),
                          const SizedBox(height: 12),
                          FutureBuilder<Map<String, int>>(
                            future: _summary,
                            builder: (context, snapshot) {
                              if (snapshot.connectionState ==
                                  ConnectionState.waiting) {
                                return const LinearProgressIndicator();
                              }
                              if (snapshot.hasError) {
                                return _errorTile(
                                    'Ringkasan gagal dimuat', snapshot.error!);
                              }
                              final metrics =
                                  (snapshot.data ?? const {}).entries.toList();
                              final colors = <String, Color>{
                                'Kamar terisi': AppTheme.teal,
                                'Kamar kosong': AppTheme.info,
                                'Pemasukan bulan ini': AppTheme.success,
                                'Tagihan terlambat': AppTheme.error,
                              };
                              final icons = <String, IconData>{
                                'Kamar terisi': Icons.bed,
                                'Kamar kosong': Icons.meeting_room_outlined,
                                'Pemasukan bulan ini':
                                    Icons.account_balance_wallet_outlined,
                                'Tagihan terlambat':
                                    Icons.warning_amber_rounded,
                              };
                              return GridView.count(
                                crossAxisCount: 2,
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                childAspectRatio: 1.7,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                children: metrics.map((entry) {
                                  final color = colors[entry.key] ??
                                      Theme.of(context).colorScheme.primary;
                                  final value =
                                      entry.key == 'Pemasukan bulan ini'
                                          ? _money.format(entry.value)
                                          : '${entry.value}';
                                  return Card(
                                    color: Colors.white,
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Text(entry.key,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .bodyMedium
                                                  ?.copyWith(
                                                      color: AppTheme
                                                          .textSecondary)),
                                          const SizedBox(height: 7),
                                          Text(value,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: Theme.of(context)
                                                  .textTheme
                                                  .titleLarge
                                                  ?.copyWith(
                                                      color: color,
                                                      fontWeight:
                                                          FontWeight.bold)),
                                          const SizedBox(height: 4),
                                          Icon(
                                              icons[entry.key] ??
                                                  Icons.insights,
                                              color: color,
                                              size: 20),
                                        ],
                                      ),
                                    ),
                                  );
                                }).toList(),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          Card(
                            child: ListTile(
                              leading: const Icon(Icons.book_online_outlined),
                              title: const Text('Booking masuk'),
                              subtitle: const Text(
                                  'Lihat booking pada kos milik Anda.'),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => context.push('/pemilik/booking'),
                            ),
                          ),
                          Card(
                            child: FutureBuilder<bool>(
                              future: _verification,
                              builder: (context, snapshot) => ListTile(
                                leading:
                                    const Icon(Icons.verified_user_outlined),
                                title: const Text('Status verifikasi mitra'),
                                subtitle: Text(snapshot.hasError
                                    ? 'Status gagal dimuat: ${snapshot.error}'
                                    : snapshot.data == true
                                        ? 'Akun mitra terverifikasi.'
                                        : snapshot.connectionState ==
                                                ConnectionState.waiting
                                            ? 'Memuat status...'
                                            : 'Akun belum terverifikasi.'),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
                          Row(
                            children: [
                              Expanded(
                                child: Text('Pendapatan 6 bulan',
                                    style:
                                        Theme.of(context).textTheme.titleLarge),
                              ),
                              TextButton(
                                onPressed: () =>
                                    context.push('/pemilik/keuangan'),
                                child: const Text('Laporan'),
                              ),
                            ],
                          ),
                          FutureBuilder<List<Map<String, dynamic>>>(
                            future: _invoices,
                            builder: (context, snapshot) {
                              if (snapshot.connectionState ==
                                  ConnectionState.waiting) {
                                return const LinearProgressIndicator();
                              }
                              if (snapshot.hasError) {
                                return _errorTile(
                                    'Pemasukan gagal dimuat', snapshot.error!);
                              }
                              final invoices = snapshot.data ?? [];
                              return Column(
                                children: [
                                  Card(
                                    color: Colors.white,
                                    child: Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: SizedBox(
                                        height: 210,
                                        child: _revenueChart(invoices),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 14),
                                  _upcomingInvoices(invoices),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 14),
                          const SizedBox(height: 16),
                          _propertySection(),
                        ],
                ),
              ),
            ),
            if (_deleteDialogKind != null)
              Positioned.fill(child: _deleteDialogOverlay()),
          ],
        ),
      );

  Widget _propertySection() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Kos saya',
                    style: Theme.of(context).textTheme.titleLarge),
              ),
              FilledButton.icon(
                onPressed: _create,
                icon: const Icon(Icons.add),
                label: const Text('Tambah kos'),
              ),
            ],
          ),
          FutureBuilder<List<Map<String, dynamic>>>(
            future: _properties,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(20),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              if (snapshot.hasError) {
                return _errorTile('Daftar kos gagal dimuat', snapshot.error!);
              }
              final properties = snapshot.data ?? [];
              if (properties.isEmpty) {
                return const Card(
                  child: ListTile(
                    leading: Icon(Icons.home_work_outlined),
                    title: Text('Belum ada kos'),
                    subtitle: Text('Tekan Tambah kos untuk mulai.'),
                  ),
                );
              }
              return Column(
                children: properties
                    .map((property) => Card(
                          child: ListTile(
                            leading: _listingPhotoThumbnail(property),
                            title: Text('${property['name'] ?? 'Kos'}'),
                            subtitle: Text(
                              [
                                property['address']?.toString() ?? '',
                                if ((property['address_note'] ?? '')
                                    .toString()
                                    .isNotEmpty)
                                  property['address_note'].toString(),
                                'Rp ${property['monthly_price']} • ${property['gender']}',
                                'Status: ${property['status']} • Kamar tersedia: ${property['rooms_available']}/${property['rooms_total']}',
                              ].join('\n'),
                            ),
                            isThreeLine: true,
                            trailing: IconButton(
                              tooltip: 'Edit profil kos',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _editProperty(property),
                            ),
                          ),
                        ))
                    .toList(),
              );
            },
          ),
        ],
      );

  Widget _profilePropertySection() => FutureBuilder<List<Map<String, dynamic>>>(
        future: _properties,
        builder: (context, snapshot) {
          final properties = snapshot.data ?? const <Map<String, dynamic>>[];
          final theme = Theme.of(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Kos saya', style: theme.textTheme.titleLarge),
                        Text(
                          '${properties.length} kos terdaftar',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _create,
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Tambah kos'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              if (snapshot.connectionState == ConnectionState.waiting)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: AppSpacing.s32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (snapshot.hasError)
                _errorTile('Daftar kos gagal dimuat', snapshot.error!)
              else if (properties.isEmpty)
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSpacing.s20),
                    child: Column(
                      children: [
                        Icon(Icons.home_work_outlined,
                            size: 36, color: theme.colorScheme.primary),
                        const SizedBox(height: AppSpacing.s8),
                        Text('Belum ada kos',
                            style: theme.textTheme.titleMedium),
                        const SizedBox(height: AppSpacing.s4),
                        Text(
                          'Tambahkan profil kos untuk mulai mengelola kamar.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...properties.map(_profilePropertyCard),
            ],
          );
        },
      );

  Widget _profilePropertyCard(Map<String, dynamic> property) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final status = property['status']?.toString() ?? 'pending';
    final statusLabel = switch (status) {
      'approved' => 'Disetujui',
      'rejected' => 'Ditolak',
      _ => 'Diproses',
    };
    final statusColor = switch (status) {
      'approved' => dark ? AppColors.darkSuccess : AppTheme.success,
      'rejected' => dark ? AppColors.darkError : AppTheme.error,
      _ => dark ? AppColors.darkWarning : AppTheme.warning,
    };
    final statusBackground = switch (status) {
      'approved' => dark ? AppColors.darkSuccessBg : AppColors.successBg,
      'rejected' => dark ? AppColors.darkErrorBg : AppColors.errorBg,
      _ => dark ? AppColors.darkWarningBg : AppColors.warningBg,
    };
    final total = (property['rooms_total'] as num?)?.toInt() ?? 0;
    final available = (property['rooms_available'] as num?)?.toInt() ?? 0;
    final monthlyPrice = (property['monthly_price'] as num?)?.toInt() ?? 0;
    final gender = property['gender']?.toString() ?? 'campur';
    final genderLabel = switch (gender) {
      'putra' => 'Putra',
      'putri' => 'Putri',
      _ => 'Campur',
    };

    return Card(
      margin: const EdgeInsets.only(bottom: AppSpacing.s12),
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.dividerColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _profilePhoto(property, dark: dark),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        property['name']?.toString() ?? 'Kos',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        property['address']?.toString() ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.s4),
                Column(
                  children: [
                    IconButton(
                      tooltip: 'Edit kos ${property['name'] ?? ''}',
                      onPressed: () => _editProperty(property),
                      style: IconButton.styleFrom(
                        fixedSize: const Size(44, 44),
                        side: BorderSide(color: theme.dividerColor),
                        foregroundColor: theme.colorScheme.primary,
                      ),
                      icon: const Icon(Icons.edit_outlined, size: 19),
                    ),
                    const SizedBox(height: AppSpacing.s8),
                    IconButton(
                      tooltip: 'Hapus kos ${property['name'] ?? ''}',
                      onPressed: () => _deleteProperty(property),
                      style: IconButton.styleFrom(
                        fixedSize: const Size(44, 44),
                        side: const BorderSide(color: Color(0xFFFECACA)),
                        backgroundColor: AppColors.errorBg,
                        foregroundColor: AppColors.error,
                      ),
                      icon: const Icon(Icons.delete_outline, size: 19),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            Wrap(
              spacing: AppSpacing.s8,
              runSpacing: AppSpacing.s8,
              children: [
                _propertyBadge(
                  genderLabel,
                  dark ? AppColors.darkPrimaryContainer : AppTheme.mint,
                  dark ? AppColors.darkPrimary : AppTheme.mintText,
                ),
                _propertyBadge(
                  statusLabel,
                  statusBackground,
                  statusColor,
                  icon: status == 'approved'
                      ? Icons.check
                      : status == 'rejected'
                          ? Icons.close
                          : Icons.schedule,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.s12),
            Divider(height: 1, color: theme.dividerColor),
            Padding(
              padding: const EdgeInsets.only(top: AppSpacing.s12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Harga',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            )),
                        Text(
                          '${_money.format(monthlyPrice)} /bulan',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: theme.colorScheme.primary,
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
                      Text('Kamar tersedia',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          )),
                      Text(
                        '$available dari $total',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profilePhoto(Map<String, dynamic> property, {required bool dark}) {
    final path = property['photo_path']?.toString();
    final placeholder = Container(
      width: 72,
      height: 72,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: dark ? AppColors.darkSurfaceHigh : AppColors.primaryContainer,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(
        Icons.home_work_outlined,
        size: 28,
        color: dark ? AppColors.darkPrimary : AppColors.primaryDark,
      ),
    );
    if (path == null || path.isEmpty || AppConfig.useMockData) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: placeholder,
      );
    }
    final url =
        Supabase.instance.client.storage.from('kos-photos').getPublicUrl(path);
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.network(
        url,
        width: 72,
        height: 72,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder,
      ),
    );
  }

  Widget _propertyBadge(String label, Color background, Color foreground,
          {IconData? icon}) =>
      DecoratedBox(
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: foreground),
              const SizedBox(width: 4),
            ],
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ]),
        ),
      );

  Widget _listingPhotoThumbnail(Map<String, dynamic> property) {
    final path = property['photo_path']?.toString();
    if (path == null || path.isEmpty || AppConfig.useMockData) {
      return const Icon(Icons.home_work_outlined);
    }
    final url =
        Supabase.instance.client.storage.from('kos-photos').getPublicUrl(path);
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        url,
        width: 52,
        height: 52,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => const Icon(Icons.home_work_outlined),
      ),
    );
  }

  Widget _revenueChart(List<Map<String, dynamic>> invoices) {
    final now = DateTime.now();
    final months =
        List.generate(6, (i) => DateTime(now.year, now.month - 5 + i));
    final totals = months.map((month) {
      return invoices.where((invoice) {
        final date = DateTime.tryParse(invoice['created_at']?.toString() ?? '');
        return invoice['status'] == 'paid' &&
            date != null &&
            date.year == month.year &&
            date.month == month.month;
      }).fold<double>(
          0,
          (sum, invoice) =>
              sum + ((invoice['amount'] as num?)?.toDouble() ?? 0));
    }).toList();
    final maxY = totals.fold<double>(
        1, (current, value) => value > current ? value : current);
    return BarChart(
      BarChartData(
        maxY: maxY * 1.2,
        barGroups: [
          for (var i = 0; i < totals.length; i++)
            BarChartGroupData(
              x: i,
              barRods: [
                BarChartRodData(
                  toY: totals[i],
                  width: 22,
                  color: i == totals.length - 1
                      ? AppTheme.teal
                      : AppTheme.chartBar,
                  borderRadius: BorderRadius.circular(5),
                ),
              ],
            ),
        ],
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          topTitles:
              const AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              getTitlesWidget: (value, _) {
                final index = value.toInt();
                if (index < 0 || index >= months.length) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(DateFormat('MMM', 'id_ID').format(months[index]),
                      style: const TextStyle(color: AppTheme.textSecondary)),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _upcomingInvoices(List<Map<String, dynamic>> invoices) {
    final now = DateTime.now();
    final due = invoices.where((invoice) {
      final date = DateTime.tryParse(invoice['due_at']?.toString() ?? '');
      return invoice['status'] == 'unpaid' && date != null;
    }).toList()
      ..sort(
          (a, b) => (a['due_at'] as String).compareTo(b['due_at'] as String));
    final visible = due.take(3).toList();
    return Card(
      color: Colors.white,
      child: Column(
        children: [
          ListTile(
            title: const Text('Jatuh tempo terdekat',
                style: TextStyle(fontWeight: FontWeight.w700)),
            trailing: TextButton(
              onPressed: () => context.push('/pemilik/keuangan'),
              child: const Text('Lihat semua'),
            ),
          ),
          if (visible.isEmpty)
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 18),
              child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Tidak ada tagihan yang belum lunas.')),
            )
          else
            ...visible.map((invoice) {
              final dueDate = DateTime.parse(invoice['due_at'] as String);
              final overdue = dueDate.isBefore(now);
              final amount = (invoice['amount'] as num?)?.toInt() ?? 0;
              return ListTile(
                title: Text(
                    '${invoice['customer_name'] ?? 'Penghuni'} · ${invoice['listing_name'] ?? 'Kos'}'),
                subtitle: Text(
                    'Jatuh tempo ${DateFormat('d MMM', 'id_ID').format(dueDate)} · ${_money.format(amount)}'),
                trailing: _statusPill(overdue ? 'rejected' : 'pending',
                    label: overdue ? 'Terlambat' : 'Belum lunas'),
                onTap: () => context.push('/pemilik/keuangan'),
              );
            }),
        ],
      ),
    );
  }

  Widget _statusPill(String status, {String? label}) => DecoratedBox(
        decoration: BoxDecoration(
          color: status == 'rejected'
              ? AppTheme.errorContainer
              : AppTheme.warningContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(label ?? status,
              style: TextStyle(
                color: status == 'rejected' ? AppTheme.error : AppTheme.warning,
                fontWeight: FontWeight.w600,
              )),
        ),
      );

  Widget _errorTile(String title, Object error) => Card(
        color: Theme.of(context).colorScheme.errorContainer,
        child: ListTile(
          leading: const Icon(Icons.error_outline),
          title: Text(title),
          subtitle: SelectableText('$error'),
        ),
      );

  Future<void> _pickPropertyPhoto({
    required BuildContext dialogContext,
    required StateSetter setDialog,
    required ValueChanged<XFile> onSelected,
  }) async {
    try {
      final photo = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
        maxWidth: 1800,
      );
      if (photo == null || !dialogContext.mounted) return;
      setDialog(() => onSelected(photo));
    } catch (error) {
      if (!dialogContext.mounted) return;
      ScaffoldMessenger.of(dialogContext).showSnackBar(
        SnackBar(content: Text('Foto kos tidak dapat dipilih: $error')),
      );
    }
  }

  Widget _propertyPhotoField({
    required BuildContext dialogContext,
    required StateSetter setDialog,
    required XFile? selectedPhoto,
    String? existingPhotoPath,
    required ValueChanged<XFile> onSelected,
    bool compact = false,
  }) {
    final publicUrl = AppConfig.useMockData ||
            existingPhotoPath == null ||
            existingPhotoPath.isEmpty
        ? null
        : Supabase.instance.client.storage
            .from('kos-photos')
            .getPublicUrl(existingPhotoPath);
    final preview = selectedPhoto != null
        ? Image.file(File(selectedPhoto.path), fit: BoxFit.cover)
        : publicUrl != null
            ? Image.network(
                publicUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const Icon(Icons.home_outlined),
              )
            : const Icon(Icons.home_outlined, size: 30);
    if (compact) {
      return Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(dialogContext).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(width: 72, height: 72, child: preview),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Foto kos',
                    style: Theme.of(dialogContext).textTheme.labelLarge),
                const SizedBox(height: 6),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: OutlinedButton.icon(
                    onPressed: () => _pickPropertyPhoto(
                      dialogContext: dialogContext,
                      setDialog: setDialog,
                      onSelected: onSelected,
                    ),
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: Text(selectedPhoto != null || publicUrl != null
                        ? 'Ganti foto kos'
                        : 'Pilih foto kos'),
                  ),
                ),
              ],
            ),
          ),
        ]),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (selectedPhoto != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child:
                SizedBox(height: 150, width: double.infinity, child: preview),
          )
        else if (publicUrl != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child:
                SizedBox(height: 150, width: double.infinity, child: preview),
          )
        else
          Container(
            height: 92,
            decoration: BoxDecoration(
              color: Theme.of(dialogContext).colorScheme.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.add_a_photo_outlined, size: 32),
          ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _pickPropertyPhoto(
            dialogContext: dialogContext,
            setDialog: setDialog,
            onSelected: onSelected,
          ),
          icon: const Icon(Icons.photo_library_outlined),
          label: Text(selectedPhoto != null || publicUrl != null
              ? 'Ganti foto kos'
              : 'Pilih foto kos'),
        ),
      ],
    );
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Sesi mitra di perangkat ini akan diakhiri.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Keluar')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await context.read<AuthProvider>().signOut();
      if (mounted) context.go('/masuk');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal keluar: $error')),
        );
      }
    }
  }

  Future<void> _chooseLocation({
    required BuildContext dialogContext,
    required StateSetter setDialog,
    required TextEditingController address,
    required ValueChanged<OwnerLocationSelection> onSelected,
    String initialAddress = '',
    double? initialLatitude,
    double? initialLongitude,
  }) async {
    final location = await showDialog<OwnerLocationSelection>(
      context: dialogContext,
      builder: (_) => OwnerLocationPickerDialog(
        initialAddress: initialAddress,
        initialLatitude: initialLatitude,
        initialLongitude: initialLongitude,
      ),
    );
    if (location == null || !dialogContext.mounted) return;
    setDialog(() {
      address.text = location.address;
      onSelected(location);
    });
  }

  Future<void> _create() async {
    final name = TextEditingController();
    final address = TextEditingController();
    final addressNote = TextEditingController();
    final description = TextEditingController();
    final price = TextEditingController();
    OwnerLocationSelection? selectedLocation;
    XFile? selectedPhoto;
    var gender = 'campur';
    String? validationError;
    final result = await showDialog<Map<String, String>>(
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
                      child: Text('Tambah kos',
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
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _propertyPhotoField(
                    dialogContext: dialog,
                    setDialog: setDialog,
                    selectedPhoto: selectedPhoto,
                    onSelected: (photo) => selectedPhoto = photo,
                    compact: true,
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: name,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(labelText: 'Nama kos *'),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: address,
                    readOnly: true,
                    onTap: () => _chooseLocation(
                      dialogContext: dialog,
                      setDialog: setDialog,
                      address: address,
                      onSelected: (location) => selectedLocation = location,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Alamat lengkap *',
                      hintText: 'Pilih GPS, cari alamat, atau titik di peta',
                      suffixIcon: IconButton(
                        tooltip: 'Pilih lokasi kos',
                        onPressed: () => _chooseLocation(
                          dialogContext: dialog,
                          setDialog: setDialog,
                          address: address,
                          onSelected: (location) => selectedLocation = location,
                        ),
                        icon: const Icon(Icons.location_searching),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: addressNote,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Keterangan alamat (opsional)',
                      hintText: 'Contoh: gang samping minimarket, pagar hijau',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                        child: TextField(
                      controller: price,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          labelText: 'Harga bulanan (Rp) *'),
                    )),
                    const SizedBox(width: 12),
                    Expanded(
                        child: DropdownButtonFormField<String>(
                      initialValue: gender,
                      decoration:
                          const InputDecoration(labelText: 'Tipe penghuni'),
                      items: const [
                        DropdownMenuItem(value: 'putra', child: Text('Putra')),
                        DropdownMenuItem(value: 'putri', child: Text('Putri')),
                        DropdownMenuItem(
                            value: 'campur', child: Text('Campur')),
                      ],
                      onChanged: (value) =>
                          setDialog(() => gender = value ?? gender),
                    )),
                  ]),
                  const SizedBox(height: 14),
                  TextField(
                    controller: description,
                    minLines: 3,
                    maxLines: 3,
                    decoration: const InputDecoration(labelText: 'Deskripsi'),
                  ),
                  if (validationError != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        validationError!,
                        style: TextStyle(
                            color: Theme.of(dialog).colorScheme.error),
                      ),
                    ),
                ]),
              )),
              Divider(height: 1, color: Theme.of(dialog).dividerColor),
              Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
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
                              final parsedPrice = int.tryParse(price.text);
                              if (name.text.trim().isNotEmpty &&
                                  address.text.trim().isNotEmpty &&
                                  parsedPrice != null &&
                                  parsedPrice > 0 &&
                                  selectedLocation != null) {
                                Navigator.pop(dialog, {
                                  'name': name.text.trim(),
                                  'address': address.text.trim(),
                                  'addressNote': addressNote.text.trim(),
                                  'description': description.text.trim(),
                                  'price': '$parsedPrice',
                                  'gender': gender,
                                  'latitude': '${selectedLocation!.latitude}',
                                  'longitude': '${selectedLocation!.longitude}',
                                });
                              } else {
                                setDialog(() => validationError =
                                    'Lengkapi nama dan harga, lalu pilih lokasi kos.');
                              }
                            },
                            child: const Text('Simpan kos'))),
                  ])),
            ]),
          ),
        ),
      ),
    );
    if (result == null || !mounted) {
      name.dispose();
      address.dispose();
      addressNote.dispose();
      description.dispose();
      price.dispose();
      return;
    }
    try {
      await _repository.createProperty(
        name: result['name']!,
        address: result['address']!,
        addressNote: result['addressNote']!,
        description: result['description']!,
        monthlyPrice: int.parse(result['price']!),
        gender: result['gender']!,
        latitude: double.parse(result['latitude']!),
        longitude: double.parse(result['longitude']!),
        photoBytes:
            selectedPhoto == null ? null : await selectedPhoto!.readAsBytes(),
      );
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(AppConfig.useMockData
              ? 'Kos disimpan di mode demo.'
              : 'Kos dikirim ke Supabase untuk moderasi.'),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kos gagal disimpan: $error')),
        );
      }
    } finally {
      name.dispose();
      address.dispose();
      addressNote.dispose();
      description.dispose();
      price.dispose();
    }
  }

  Future<void> _deleteProperty(Map<String, dynamic> property) async {
    final id = property['id']?.toString();
    if (id == null || id.isEmpty) return;
    final name = property['name']?.toString() ?? 'Kos';

    List<Map<String, dynamic>> blockingOccupants;
    try {
      final rooms = await _repository.listOwnerRooms();
      final occupants = await _repository.listOwnerOccupants();
      blockingOccupants = occupants
          .where((occupant) =>
              occupant['listing_id']?.toString() == id &&
              occupant['status']?.toString() == 'accepted')
          .toList();

      final occupiedRooms = rooms.where((room) =>
          room['listing_id']?.toString() == id &&
          room['status']?.toString() == 'occupied');
      for (final room in occupiedRooms) {
        final roomId = room['id']?.toString();
        final alreadyListed = blockingOccupants.any(
          (occupant) => occupant['room_id']?.toString() == roomId,
        );
        if (!alreadyListed) {
          blockingOccupants.add({
            'customer_name': 'Penghuni',
            'room_label': room['label']?.toString(),
            'status': 'accepted',
          });
        }
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Status penghuni gagal diperiksa: $error'),
        ),
      );
      return;
    }

    if (!mounted) return;
    if (blockingOccupants.isNotEmpty) {
      final viewOccupants =
          await _showOccupiedPropertyDialog(name, blockingOccupants);
      if (viewOccupants == true && mounted) {
        context.go('/pemilik/penghuni');
      }
      return;
    }

    final confirmed = await _showDeleteConfirmation(name);
    if (confirmed != true || !mounted) return;

    try {
      await _repository.deleteProperty(id);
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kos "$name" berhasil dihapus dari daftar.')),
      );
    } catch (error) {
      if (!mounted) return;
      final message = error.toString().toLowerCase();
      if (message.contains('kamar terisi') ||
          message.contains('booking yang sudah dikonfirmasi')) {
        List<Map<String, dynamic>> occupants = [];
        try {
          occupants = (await _repository.listOwnerOccupants())
              .where((occupant) =>
                  occupant['listing_id']?.toString() == id &&
                  occupant['status']?.toString() == 'accepted')
              .toList();
        } catch (_) {
          // Show the blocker explanation even if occupant details cannot load.
        }
        if (!mounted) return;
        final viewOccupants =
            await _showOccupiedPropertyDialog(name, occupants);
        if (viewOccupants == true && mounted) {
          context.go('/pemilik/penghuni');
        }
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kos gagal dihapus: $error')),
      );
    }
  }

  Future<bool?> _showDeleteConfirmation(String propertyName) =>
      _openDeleteOverlay(
          _DeleteDialogKind.confirmation, propertyName, const []);

  Future<bool?> _showOccupiedPropertyDialog(
    String propertyName,
    List<Map<String, dynamic>> occupants,
  ) =>
      _openDeleteOverlay(
        _DeleteDialogKind.occupied,
        propertyName,
        occupants,
      );

  Future<bool?> _openDeleteOverlay(
    _DeleteDialogKind kind,
    String propertyName,
    List<Map<String, dynamic>> occupants,
  ) {
    if (!mounted) return Future<bool?>.value();
    if (_deleteDialogCompleter != null) {
      return _deleteDialogCompleter!.future;
    }
    final completer = Completer<bool?>();
    _deleteConfirmationController.clear();
    setState(() {
      _deleteDialogKind = kind;
      _deleteDialogPropertyName = propertyName;
      _deleteDialogOccupants = List<Map<String, dynamic>>.from(occupants);
      _deleteDialogCompleter = completer;
    });
    return completer.future;
  }

  void _finishDeleteOverlay(bool? result) {
    final completer = _deleteDialogCompleter;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _deleteDialogKind = null;
      _deleteDialogPropertyName = '';
      _deleteDialogOccupants = [];
      _deleteDialogCompleter = null;
    });
    if (completer != null && !completer.isCompleted) {
      completer.complete(result);
    }
  }

  Widget _deleteDialogOverlay() => Material(
        color: AppColors.scrim,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.s16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: _deleteDialogKind == _DeleteDialogKind.confirmation
                    ? _buildDeleteConfirmationDialog()
                    : _buildOccupiedDeleteDialog(),
              ),
            ),
          ),
        ),
      );

  Widget _buildDeleteConfirmationDialog() => AlertDialog(
        insetPadding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        icon: Container(
          width: 56,
          height: 56,
          decoration: const BoxDecoration(
            color: AppColors.errorBg,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(Icons.delete_outline,
              color: AppColors.error, size: 28),
        ),
        title: Text(
          'Hapus kos "$_deleteDialogPropertyName"?',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Kos ini tidak lagi ditampilkan. Riwayat transaksi tetap disimpan.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              Container(
                padding: const EdgeInsets.all(AppSpacing.s12),
                decoration: BoxDecoration(
                  color: AppColors.errorBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DeleteNotice(
                        text: 'Kamar dan fotonya tidak lagi ditampilkan.'),
                    SizedBox(height: AppSpacing.s8),
                    _DeleteNotice(
                        text: 'Booking yang belum dikonfirmasi dibatalkan.'),
                    SizedBox(height: AppSpacing.s8),
                    _DeleteNotice(text: 'Tagihan lunas tetap ada di laporan.'),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s16),
              const Text.rich(
                TextSpan(
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                  children: [
                    TextSpan(text: 'Ketik '),
                    TextSpan(
                      text: 'Hapus',
                      style: TextStyle(color: AppColors.error),
                    ),
                    TextSpan(text: ' untuk mengonfirmasi'),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.s8),
              TextField(
                controller: _deleteConfirmationController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Hapus',
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.s12,
                    vertical: AppSpacing.s12,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: AppColors.error, width: 1.5),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide:
                        const BorderSide(color: AppColors.error, width: 1.5),
                  ),
                ),
              ),
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          Row(
            children: [
              Expanded(
                flex: 10,
                child: OutlinedButton(
                  onPressed: () => _finishDeleteOverlay(false),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Batal'),
                ),
              ),
              const SizedBox(width: AppSpacing.s8),
              Expanded(
                flex: 13,
                child: FilledButton(
                  onPressed: _deleteConfirmationController.text == 'Hapus'
                      ? () => _finishDeleteOverlay(true)
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.error,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Hapus kos'),
                ),
              ),
            ],
          ),
        ],
      );

  Widget _buildOccupiedDeleteDialog() => AlertDialog(
        insetPadding: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        icon: Container(
          width: 56,
          height: 56,
          decoration: const BoxDecoration(
            color: AppColors.warningBg,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: const Icon(
            Icons.warning_amber_rounded,
            color: AppColors.warning,
            size: 28,
          ),
        ),
        title: const Text(
          'Kos belum bisa dihapus',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Masih ada penghuni aktif di kos "$_deleteDialogPropertyName". Selesaikan dulu sebelum menghapus.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              if (_deleteDialogOccupants.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.s16),
                Container(
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    border: Border.all(color: AppColors.border),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: [
                      for (var index = 0;
                          index < _deleteDialogOccupants.length && index < 4;
                          index++) ...[
                        if (index > 0)
                          const Divider(height: 1, color: AppColors.border),
                        _ActiveOccupantRow(
                            occupant: _deleteDialogOccupants[index]),
                      ],
                    ],
                  ),
                ),
                if (_deleteDialogOccupants.length > 4) ...[
                  const SizedBox(height: AppSpacing.s8),
                  Text(
                    'dan ${_deleteDialogOccupants.length - 4} penghuni lainnya',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ],
              const SizedBox(height: AppSpacing.s16),
              const Text(
                'Selesaikan masa sewa dari menu Penghuni. Kos bisa dihapus setelah tidak ada penghuni aktif.',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        actions: [
          SizedBox(
            width: double.infinity,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  onPressed: () => _finishDeleteOverlay(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Lihat penghuni'),
                ),
                const SizedBox(height: AppSpacing.s8),
                OutlinedButton(
                  onPressed: () => _finishDeleteOverlay(false),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('Mengerti'),
                ),
              ],
            ),
          ),
        ],
      );

  Future<void> _editProperty(Map<String, dynamic> property) async {
    final name = TextEditingController(text: '${property['name'] ?? ''}');
    final address = TextEditingController(text: '${property['address'] ?? ''}');
    final addressNote =
        TextEditingController(text: '${property['address_note'] ?? ''}');
    final description =
        TextEditingController(text: '${property['description'] ?? ''}');
    final price =
        TextEditingController(text: '${property['monthly_price'] ?? ''}');
    final initialLatitude = double.tryParse('${property['latitude'] ?? ''}');
    final initialLongitude = double.tryParse('${property['longitude'] ?? ''}');
    OwnerLocationSelection? selectedLocation;
    XFile? selectedPhoto;
    if (initialLatitude != null && initialLongitude != null) {
      selectedLocation = OwnerLocationSelection(
        address: address.text,
        latitude: initialLatitude,
        longitude: initialLongitude,
      );
    }
    var gender = property['gender']?.toString() ?? 'campur';
    String? validationError;
    final values = await showDialog<Map<String, String>>(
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
                      child: Text('Edit profil kos',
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
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  _propertyPhotoField(
                    dialogContext: dialog,
                    setDialog: setDialog,
                    selectedPhoto: selectedPhoto,
                    existingPhotoPath: property['photo_path']?.toString(),
                    onSelected: (photo) => selectedPhoto = photo,
                    compact: true,
                  ),
                  const SizedBox(height: 14),
                  TextField(
                      controller: name,
                      decoration:
                          const InputDecoration(labelText: 'Nama kos *')),
                  TextField(
                    controller: address,
                    readOnly: true,
                    onTap: () => _chooseLocation(
                      dialogContext: dialog,
                      setDialog: setDialog,
                      address: address,
                      onSelected: (location) => selectedLocation = location,
                      initialAddress: selectedLocation?.address ?? address.text,
                      initialLatitude: selectedLocation?.latitude,
                      initialLongitude: selectedLocation?.longitude,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Alamat *',
                      hintText: 'Pilih GPS, cari alamat, atau titik di peta',
                      suffixIcon: IconButton(
                        tooltip: 'Pilih lokasi kos',
                        onPressed: () => _chooseLocation(
                          dialogContext: dialog,
                          setDialog: setDialog,
                          address: address,
                          onSelected: (location) => selectedLocation = location,
                          initialAddress:
                              selectedLocation?.address ?? address.text,
                          initialLatitude: selectedLocation?.latitude,
                          initialLongitude: selectedLocation?.longitude,
                        ),
                        icon: const Icon(Icons.location_searching),
                      ),
                    ),
                  ),
                  TextField(
                    controller: addressNote,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Keterangan alamat (opsional)',
                      hintText: 'Contoh: gang samping minimarket, pagar hijau',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                        child: TextField(
                            controller: price,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(
                                labelText: 'Harga bulanan (Rp) *'))),
                    const SizedBox(width: 12),
                    Expanded(
                        child: DropdownButtonFormField<String>(
                      initialValue: gender,
                      decoration:
                          const InputDecoration(labelText: 'Tipe penghuni'),
                      items: const [
                        DropdownMenuItem(value: 'putra', child: Text('Putra')),
                        DropdownMenuItem(value: 'putri', child: Text('Putri')),
                        DropdownMenuItem(
                            value: 'campur', child: Text('Campur')),
                      ],
                      onChanged: (value) =>
                          setDialog(() => gender = value ?? gender),
                    )),
                  ]),
                  const SizedBox(height: 14),
                  TextField(
                      controller: description,
                      minLines: 3,
                      maxLines: 3,
                      decoration:
                          const InputDecoration(labelText: 'Deskripsi')),
                  if (validationError != null)
                    Align(
                        alignment: Alignment.centerLeft,
                        child: Text(validationError!,
                            style: TextStyle(
                                color: Theme.of(dialog).colorScheme.error))),
                ]),
              )),
              Divider(height: 1, color: Theme.of(dialog).dividerColor),
              Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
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
                            final parsedPrice = int.tryParse(price.text);
                            if (name.text.trim().isNotEmpty &&
                                address.text.trim().isNotEmpty &&
                                parsedPrice != null &&
                                parsedPrice > 0 &&
                                selectedLocation != null) {
                              Navigator.pop(dialog, {
                                'name': name.text.trim(),
                                'address': address.text.trim(),
                                'addressNote': addressNote.text.trim(),
                                'description': description.text.trim(),
                                'price': '$parsedPrice',
                                'gender': gender,
                                'latitude': '${selectedLocation!.latitude}',
                                'longitude': '${selectedLocation!.longitude}',
                              });
                            } else {
                              setDialog(() => validationError =
                                  'Periksa nama dan harga, lalu pilih lokasi kos.');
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
      for (final controller in [
        name,
        address,
        addressNote,
        description,
        price,
      ]) {
        controller.dispose();
      }
      return;
    }
    try {
      await _repository.updateProperty(
        id: property['id'] as String,
        name: values['name']!,
        address: values['address']!,
        addressNote: values['addressNote']!,
        description: values['description']!,
        monthlyPrice: int.parse(values['price']!),
        gender: values['gender']!,
        latitude: double.parse(values['latitude']!),
        longitude: double.parse(values['longitude']!),
        photoBytes:
            selectedPhoto == null ? null : await selectedPhoto!.readAsBytes(),
      );
      if (mounted) {
        setState(_reload);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profil kos berhasil diperbarui.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Profil kos gagal diperbarui: $error')),
        );
      }
    } finally {
      for (final controller in [
        name,
        address,
        addressNote,
        description,
        price,
      ]) {
        controller.dispose();
      }
    }
  }
}

class _DeleteNotice extends StatelessWidget {
  const _DeleteNotice({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.warning_amber_rounded,
              size: 16, color: AppColors.error),
          const SizedBox(width: AppSpacing.s8),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(
                color: AppColors.error,
                fontSize: 13,
                height: 1.4,
              ),
            ),
          ),
        ],
      );
}

class _ActiveOccupantRow extends StatelessWidget {
  const _ActiveOccupantRow({required this.occupant});

  final Map<String, dynamic> occupant;

  @override
  Widget build(BuildContext context) {
    final name = occupant['customer_name']?.toString().trim().isNotEmpty == true
        ? occupant['customer_name'].toString()
        : 'Penghuni';
    final room = occupant['room_label']?.toString();
    final moveIn = DateTime.tryParse(occupant['move_in']?.toString() ?? '');
    final parts = name.trim().split(RegExp(r'\s+'));
    final details = [
      if (room != null && room.isNotEmpty) 'Kamar $room',
      if (moveIn != null)
        'sejak ${DateFormat('d MMM yyyy', 'id_ID').format(moveIn)}',
    ].join(' · ');
    final initials = parts.length > 1
        ? '${parts.first[0]}${parts.last[0]}'.toUpperCase()
        : name
            .trim()
            .substring(0, name.trim().length.clamp(1, 2).toInt())
            .toUpperCase();

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.s12,
        vertical: AppSpacing.s8,
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: AppColors.primaryContainer,
            foregroundColor: AppColors.primaryDark,
            child: Text(
              initials,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  details.isEmpty ? 'Penghuni aktif' : details,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.s8),
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.warningBg,
              borderRadius: BorderRadius.circular(999),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              child: Text(
                'Aktif',
                style: TextStyle(
                  color: AppColors.warning,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
