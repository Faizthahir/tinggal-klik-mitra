import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../data/repositories/owner_repository.dart';

class OwnerNotificationsScreen extends StatefulWidget {
  const OwnerNotificationsScreen({super.key});

  @override
  State<OwnerNotificationsScreen> createState() =>
      _OwnerNotificationsScreenState();
}

class _OwnerNotificationsScreenState extends State<OwnerNotificationsScreen> {
  final _currency = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  List<_OwnerNotice> _notices = [];
  Set<String> _readIds = {};
  bool _loading = true;
  Object? _error;

  String get _readPreferenceKey {
    final userId = AppConfig.useMockData
        ? 'demo'
        : Supabase.instance.client.auth.currentUser?.id ?? 'anonymous';
    return 'mitra_read_notifications_$userId';
  }

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final bookingFuture =
          context.read<BookingRepository>().listOwnerBookings();
      final ownerRepository = context.read<OwnerRepository>();
      final invoiceFuture = ownerRepository.listOwnerInvoices();
      final verificationFuture = ownerRepository
          .ownerVerificationRecord()
          .then<Map<String, dynamic>?>((value) => value)
          .catchError((_) => null);
      final results = await Future.wait<Object?>([
        bookingFuture,
        invoiceFuture,
        verificationFuture,
      ]);
      final bookings = results[0] as List<Map<String, dynamic>>;
      final invoices = results[1] as List<Map<String, dynamic>>;
      final verification = results[2] as Map<String, dynamic>?;
      final notices = <_OwnerNotice>[];
      final now = DateTime.now();

      for (final booking
          in bookings.where((row) => row['status'] == 'pending')) {
        final id = booking['id']?.toString();
        if (id == null || id.isEmpty) continue;
        final isSurvey = booking['kind']?.toString() == 'survey';
        final customer = booking['customer_name']?.toString() ?? 'Penghuni';
        final moveIn = DateTime.tryParse(booking['move_in']?.toString() ?? '');
        final moveInText = moveIn == null
            ? ''
            : ' Ingin mulai masuk ${DateFormat('d MMM', 'id_ID').format(moveIn.toLocal())}.';
        notices.add(_OwnerNotice(
          id: 'booking:$id',
          title: isSurvey ? 'Permintaan survei baru' : 'Booking baru',
          body:
              '$customer.$moveInText ${isSurvey ? 'Lihat permintaannya.' : 'Konfirmasi dalam 24 jam.'}',
          createdAt: _parseDate(booking['created_at']) ?? now,
          kind: _NoticeKind.booking,
          destination: '/pemilik/booking',
        ));
      }

      for (final invoice in invoices.where((row) =>
          row['status'] == 'unpaid' &&
          row['payment_submission_status'] != 'pending')) {
        final due = _parseDate(invoice['due_at']);
        if (due == null || !due.isBefore(now)) continue;
        final id = invoice['id']?.toString();
        if (id == null || id.isEmpty) continue;
        final daysLate = now.difference(due).inDays.clamp(1, 9999);
        final lateFee = (invoice['late_fee'] as num?)?.toInt() ?? 0;
        final customer = invoice['customer_name']?.toString() ?? 'Penghuni';
        final fineText =
            lateFee > 0 ? ' Denda ${_currency.format(lateFee)}.' : '';
        notices.add(_OwnerNotice(
          id: 'invoice:$id',
          title: 'Tagihan terlambat',
          body: '$customer terlambat $daysLate hari.$fineText',
          createdAt: due,
          kind: _NoticeKind.overdue,
          destination: '/pemilik/tagihan',
        ));
      }

      for (final invoice in invoices.where(
        (row) => row['payment_submission_status'] == 'pending',
      )) {
        final invoiceId = invoice['id']?.toString();
        final submissionId = invoice['payment_submission_id']?.toString();
        if (invoiceId == null || submissionId == null) continue;
        final customer = invoice['customer_name']?.toString() ?? 'Penghuni';
        final amount = (invoice['amount'] as num?)?.toInt() ?? 0;
        notices.add(_OwnerNotice(
          id: 'payment:$submissionId',
          title: 'Bukti pembayaran perlu dicek',
          body:
              '$customer mengirim bukti pembayaran ${_currency.format(amount)}. Periksa bukti dan cocokkan dana masuk.',
          createdAt: _parseDate(invoice['payment_submitted_at']) ?? now,
          kind: _NoticeKind.payment,
          destination: '/pemilik/konfirmasi-pembayaran',
          extra: invoice,
        ));
      }

      if (verification != null) {
        final status = verification['status']?.toString() ?? 'pending';
        if (status != 'draft') {
          final rejected = status == 'rejected';
          notices.add(_OwnerNotice(
            id: 'verification:${verification['updated_at'] ?? verification['created_at'] ?? status}',
            title: rejected
                ? 'Verifikasi mitra perlu diperbaiki'
                : status == 'approved'
                    ? 'Verifikasi mitra disetujui'
                    : 'Verifikasi mitra diproses',
            body: rejected
                ? verification['rejection_reason']?.toString() ??
                    'Buka verifikasi mitra untuk melihat catatan admin.'
                : status == 'approved'
                    ? 'Akun mitra sudah terverifikasi.'
                    : 'Admin sedang meninjau dokumen KTP dan foto selfie.',
            createdAt: _parseDate(
                  verification['updated_at'] ?? verification['created_at'],
                ) ??
                now,
            kind: rejected ? _NoticeKind.overdue : _NoticeKind.verification,
            destination: '/pemilik/verifikasi',
          ));
        }
      }

      notices.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final preferences = await SharedPreferences.getInstance();
      final readIds =
          preferences.getStringList(_readPreferenceKey)?.toSet() ?? <String>{};
      if (!mounted) return;
      setState(() {
        _notices = notices;
        _readIds = readIds;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error;
        _loading = false;
      });
    }
  }

  DateTime? _parseDate(Object? value) =>
      DateTime.tryParse(value?.toString() ?? '');

  Future<void> _markRead(_OwnerNotice notice) async {
    if (_readIds.contains(notice.id)) return;
    final updated = {..._readIds, notice.id};
    setState(() => _readIds = updated);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_readPreferenceKey, updated.toList());
  }

  Future<void> _markAllRead() async {
    final updated = {..._readIds, ..._notices.map((notice) => notice.id)};
    setState(() => _readIds = updated);
    final preferences = await SharedPreferences.getInstance();
    await preferences.setStringList(_readPreferenceKey, updated.toList());
  }

  Future<void> _openNotice(_OwnerNotice notice) async {
    await _markRead(notice);
    if (mounted) context.go(notice.destination, extra: notice.extra);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unreadCount = _notices.where((n) => !_readIds.contains(n.id)).length;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 16, 12),
              child: Row(children: [
                SizedBox(
                  width: 48,
                  height: 48,
                  child: OutlinedButton(
                    onPressed: () => context.canPop()
                        ? context.pop()
                        : context.go('/dashboard'),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      shape: const CircleBorder(),
                      backgroundColor: theme.colorScheme.surface,
                    ),
                    child: const Icon(Icons.arrow_back),
                  ),
                ),
                const SizedBox(width: AppSpacing.s12),
                Expanded(
                  child: Text('Notifikasi',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      )),
                ),
                TextButton(
                  onPressed: unreadCount == 0 ? null : _markAllRead,
                  child: const Text('Tandai dibaca'),
                ),
              ]),
            ),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _error != null
                      ? _errorView(theme)
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: _notices.isEmpty
                              ? ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding:
                                      const EdgeInsets.fromLTRB(20, 80, 20, 24),
                                  children: [
                                    Icon(Icons.notifications_none_outlined,
                                        size: 48,
                                        color: theme.colorScheme.primary),
                                    const SizedBox(height: AppSpacing.s12),
                                    Text(
                                      'Belum ada notifikasi',
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: AppSpacing.s4),
                                    Text(
                                      'Booking baru dan tagihan terlambat akan muncul di sini.',
                                      textAlign: TextAlign.center,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color:
                                            theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                )
                              : ListView(
                                  physics:
                                      const AlwaysScrollableScrollPhysics(),
                                  padding:
                                      const EdgeInsets.fromLTRB(20, 0, 20, 24),
                                  children: _buildGroups(),
                                ),
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _errorView(ThemeData theme) => RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 80, 20, 24),
          children: [
            Icon(Icons.error_outline, size: 42, color: theme.colorScheme.error),
            const SizedBox(height: AppSpacing.s12),
            Text('Notifikasi gagal dimuat: $_error',
                textAlign: TextAlign.center),
          ],
        ),
      );

  List<Widget> _buildGroups() {
    final now = DateUtils.dateOnly(DateTime.now());
    final today = <_OwnerNotice>[];
    final yesterday = <_OwnerNotice>[];
    final earlier = <_OwnerNotice>[];
    for (final notice in _notices) {
      final date = DateUtils.dateOnly(notice.createdAt.toLocal());
      if (date == now) {
        today.add(notice);
      } else if (date == now.subtract(const Duration(days: 1))) {
        yesterday.add(notice);
      } else {
        earlier.add(notice);
      }
    }
    final sections = <Widget>[];
    void addSection(String title, List<_OwnerNotice> notices) {
      if (notices.isEmpty) return;
      if (sections.isNotEmpty) {
        sections.add(const SizedBox(height: AppSpacing.s8));
      }
      sections.add(Padding(
        padding:
            const EdgeInsets.only(bottom: AppSpacing.s8, top: AppSpacing.s4),
        child: Text(title,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                )),
      ));
      sections.add(Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Theme.of(context).dividerColor),
        ),
        child: Column(
          children: [
            for (var i = 0; i < notices.length; i++) ...[
              _noticeRow(notices[i]),
              if (i != notices.length - 1)
                Padding(
                  padding: const EdgeInsets.only(left: 66, right: 14),
                  child:
                      Divider(height: 1, color: Theme.of(context).dividerColor),
                ),
            ],
          ],
        ),
      ));
    }

    addSection('Hari ini', today);
    addSection('Kemarin', yesterday);
    addSection('Sebelumnya', earlier);
    return sections;
  }

  Widget _noticeRow(_OwnerNotice notice) {
    final theme = Theme.of(context);
    final unread = !_readIds.contains(notice.id);
    final colors = _noticeColors(notice.kind, theme);
    return InkWell(
      onTap: () => _openNotice(notice),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: colors.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(notice.kind.icon, size: 20, color: colors.foreground),
          ),
          const SizedBox(width: AppSpacing.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notice.title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: unread ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  notice.body,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _timeLabel(notice.createdAt),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          if (unread) ...[
            const SizedBox(width: AppSpacing.s8),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: theme.colorScheme.error,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ]),
      ),
    );
  }

  ({Color background, Color foreground}) _noticeColors(
    _NoticeKind kind,
    ThemeData theme,
  ) {
    final dark = theme.brightness == Brightness.dark;
    return switch (kind) {
      _NoticeKind.booking => (
          background: dark ? AppColors.darkWarningBg : AppColors.warningBg,
          foreground: dark ? AppColors.darkWarning : AppColors.warning,
        ),
      _NoticeKind.overdue => (
          background: dark ? AppColors.darkErrorBg : AppColors.errorBg,
          foreground: dark ? AppColors.darkError : AppColors.error,
        ),
      _NoticeKind.verification => (
          background: dark
              ? AppColors.darkPrimaryContainer
              : AppColors.primaryContainer,
          foreground: dark ? AppColors.darkPrimary : AppColors.primary,
        ),
      _NoticeKind.payment => (
          background: dark
              ? AppColors.darkPrimaryContainer
              : AppColors.primaryContainer,
          foreground: dark ? AppColors.darkPrimary : AppColors.primary,
        ),
    };
  }

  String _timeLabel(DateTime timestamp) {
    final local = timestamp.toLocal();
    final difference = DateTime.now().difference(local);
    if (difference.inMinutes < 1) return 'Baru saja';
    if (difference.inHours < 1) return '${difference.inMinutes} menit lalu';
    if (difference.inHours < 24) return '${difference.inHours} jam lalu';
    if (difference.inDays == 1) {
      return 'Kemarin, ${DateFormat('HH.mm').format(local)}';
    }
    return DateFormat('d MMM, HH.mm', 'id_ID').format(local);
  }
}

enum _NoticeKind { booking, overdue, verification, payment }

extension on _NoticeKind {
  IconData get icon => switch (this) {
        _NoticeKind.booking => Icons.grid_view_rounded,
        _NoticeKind.overdue => Icons.receipt_long_outlined,
        _NoticeKind.verification => Icons.verified_user_outlined,
        _NoticeKind.payment => Icons.receipt_long_outlined,
      };
}

class _OwnerNotice {
  const _OwnerNotice({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.kind,
    required this.destination,
    this.extra,
  });

  final String id;
  final String title;
  final String body;
  final DateTime createdAt;
  final _NoticeKind kind;
  final String destination;
  final Object? extra;
}
