import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/repositories/booking_repository.dart';
import '../../../domain/providers/owner_property_selection.dart';

class OwnerBookingsScreen extends StatefulWidget {
  const OwnerBookingsScreen({super.key});
  @override
  State<OwnerBookingsScreen> createState() => _OwnerBookingsScreenState();
}

class _OwnerBookingsScreenState extends State<OwnerBookingsScreen> {
  late Future<List<Map<String, dynamic>>> _bookings;
  RealtimeChannel? _channel;
  var _filter = 'pending';
  @override
  void initState() {
    super.initState();
    _bookings = context.read<BookingRepository>().listOwnerBookings();
    final userId = AppConfig.useMockData
        ? null
        : Supabase.instance.client.auth.currentUser?.id;
    if (userId != null) {
      _channel = Supabase.instance.client
          .channel('mitra-bookings-$userId')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'bookings',
            callback: (_) {
              if (mounted) {
                setState(() => _bookings =
                    context.read<BookingRepository>().listOwnerBookings());
              }
            },
          )
          .subscribe();
    }
  }

  @override
  void dispose() {
    final channel = _channel;
    if (channel != null) {
      unawaited(Supabase.instance.client.removeChannel(channel));
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Booking masuk')),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _bookings,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return Center(
                  child: Text('Booking gagal dimuat: ${snapshot.error}'));
            }
            final selection = context.watch<OwnerPropertySelection>();
            final allBookings = snapshot.data ?? [];
            final bookings = selection.propertyId == null
                ? allBookings
                : allBookings
                    .where((booking) =>
                        booking['listing_id']?.toString() ==
                        selection.propertyId)
                    .toList();
            final filtered = bookings.where((booking) {
              if (_filter == 'all') return true;
              return booking['status'] == _filter;
            }).toList();
            return RefreshIndicator(
              onRefresh: () async => setState(
                () => _bookings =
                    context.read<BookingRepository>().listOwnerBookings(),
              ),
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.s20,
                  AppSpacing.s16,
                  AppSpacing.s20,
                  AppSpacing.s24,
                ),
                children: [
                  Text(selection.propertyName ?? 'Semua kos',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.s12),
                  Wrap(
                    spacing: AppSpacing.s8,
                    children: [
                      _filterChip('pending', 'Menunggu', bookings),
                      _filterChip('accepted', 'Dikonfirmasi', bookings),
                      _filterChip('rejected', 'Ditolak', bookings),
                      _filterChip('all', 'Semua', bookings),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  Card(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.s12),
                      child: Text(
                        'Konfirmasi dalam 24 jam agar permintaan tidak kedaluwarsa.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.s12),
                  if (filtered.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(AppSpacing.s20),
                        child: Text('Tidak ada booking pada filter ini.'),
                      ),
                    )
                  else
                    ...filtered.map(_bookingCard),
                ],
              ),
            );
          },
        ),
      );

  Widget _bookingCard(Map<String, dynamic> booking) => Card(
        margin: const EdgeInsets.only(bottom: AppSpacing.s12),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.primaryContainer,
                    foregroundColor: AppColors.onPrimaryContainer,
                    child: Text(_initials(
                        booking['customer_name']?.toString() ?? 'Penghuni')),
                  ),
                  const SizedBox(width: AppSpacing.s12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          booking['customer_name']?.toString() ?? 'Penghuni',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${booking['room_label'] ?? 'Kamar belum dipilih'} · ${booking['kind'] ?? 'booking'}',
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: AppColors.textSecondary,
                                  ),
                        ),
                      ],
                    ),
                  ),
                  _statusChip(booking['status']?.toString() ?? 'pending'),
                ],
              ),
              const SizedBox(height: AppSpacing.s12),
              Text('Kos: ${booking['listing_name'] ?? booking['listing_id']}'),
              Text('Mulai masuk ${booking['move_in'] ?? '—'}'),
              if (booking['total_amount'] != null)
                Text('Total Rp ${booking['total_amount']}'),
              if ((booking['note'] as String? ?? '').isNotEmpty)
                Text('Catatan: ${booking['note']}'),
              if (booking['status'] == 'pending') ...[
                const SizedBox(height: AppSpacing.s12),
                Wrap(
                  spacing: AppSpacing.s8,
                  children: [
                    OutlinedButton.icon(
                      onPressed: () => _respond(booking, false),
                      icon: const Icon(Icons.close),
                      label: const Text('Tolak'),
                    ),
                    FilledButton.icon(
                      onPressed: () => _respond(booking, true),
                      icon: const Icon(Icons.check),
                      label: const Text('Konfirmasi'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );

  Future<void> _respond(Map<String, dynamic> booking, bool accept) async {
    try {
      await context
          .read<BookingRepository>()
          .respond(booking['id'] as String, accept);
      if (!mounted) return;
      setState(() {
        _bookings = context.read<BookingRepository>().listOwnerBookings();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(accept ? 'Booking dikonfirmasi.' : 'Booking ditolak.'),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Status booking gagal diubah: $error')),
        );
      }
    }
  }

  Widget _filterChip(
    String value,
    String label,
    List<Map<String, dynamic>> bookings,
  ) =>
      ChoiceChip(
        label: Text(
            '$label ${value == 'all' ? bookings.length : bookings.where((b) => b['status'] == value).length}'),
        selected: _filter == value,
        onSelected: (_) => setState(() => _filter = value),
      );

  Widget _statusChip(String status) {
    final color = status == 'accepted' ? AppColors.success : AppColors.warning;
    final background =
        status == 'accepted' ? AppColors.successBg : AppColors.warningBg;
    final label = switch (status) {
      'accepted' => 'Dikonfirmasi',
      'rejected' => 'Ditolak',
      _ => 'Menunggu',
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.s8,
          vertical: AppSpacing.s4,
        ),
        child: Text(label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: color,
                )),
      ),
    );
  }

  String _initials(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .take(2)
      .map((part) => part.isEmpty ? '' : part[0])
      .join();
}
