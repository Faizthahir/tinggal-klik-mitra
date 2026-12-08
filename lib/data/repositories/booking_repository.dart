import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';

List<Map<String, dynamic>> _asStringMapList(Iterable<dynamic> rows) => rows
    .map((row) => Map<String, dynamic>.from(row as Map))
    .toList(growable: false);

abstract interface class BookingRepository {
  Future<String> createBooking(String roomId, DateTime start, DateTime end);
  Future<List<Map<String, dynamic>>> listOwnerBookings();
  Future<List<Map<String, dynamic>>> listMyBookings();
  Future<void> respond(String bookingId, bool accept);
}

class DemoBookingRepository implements BookingRepository {
  final List<Map<String, dynamic>> _rows = [];

  @override
  Future<String> createBooking(
    String roomId,
    DateTime start,
    DateTime end,
  ) async {
    final id = 'demo-${DateTime.now().millisecondsSinceEpoch}';
    _rows.add({
      'id': id,
      'listing_id': roomId,
      'created_at': DateTime.now().toIso8601String(),
      'status': 'pending',
    });
    return id;
  }

  @override
  Future<List<Map<String, dynamic>>> listOwnerBookings() async =>
      _rows.toList();

  @override
  Future<List<Map<String, dynamic>>> listMyBookings() async => _rows.toList();

  @override
  Future<void> respond(String bookingId, bool accept) async {
    final index = _rows.indexWhere((row) => row['id'] == bookingId);
    if (index >= 0) {
      _rows[index] = {
        ..._rows[index],
        'status': accept ? 'accepted' : 'rejected',
      };
    }
  }
}

class SupabaseBookingRepository implements BookingRepository {
  SupabaseBookingRepository(this.client);
  final SupabaseClient client;

  factory SupabaseBookingRepository.create() =>
      SupabaseBookingRepository(Supabase.instance.client);

  @override
  Future<String> createBooking(
    String roomId,
    DateTime start,
    DateTime end,
  ) async =>
      throw UnsupportedError(
        'Akun mitra tidak membuat booking sebagai pencari kos.',
      );

  @override
  Future<List<Map<String, dynamic>>> listOwnerBookings() async {
    final listingRows = await client
        .from('kos_listings')
        .select('id,name')
        .eq('owner_id', client.auth.currentUser!.id);
    final listingIds = listingRows.map((row) => row['id'] as String).toList();
    if (listingIds.isEmpty) return [];
    final listingNames = {
      for (final row in listingRows)
        (row as Map)['id'] as String: row['name'] as String,
    };
    final bookings = await client
        .from('bookings')
        .select(
          'id,listing_id,customer_id,customer_name,move_in,status,kind,note,created_at',
        )
        .inFilter('listing_id', listingIds)
        .order('created_at', ascending: false);
    return _asStringMapList(bookings)
        .map((row) => <String, dynamic>{
              ...row,
              'listing_name': listingNames[row['listing_id']],
            })
        .toList(growable: false);
  }

  @override
  Future<List<Map<String, dynamic>>> listMyBookings() async => _asStringMapList(
        await client
            .from('bookings')
            .select(
                'id,listing_id,customer_id,move_in,status,kind,note,created_at')
            .eq('customer_id', client.auth.currentUser!.id)
            .order('created_at', ascending: false),
      );

  @override
  Future<void> respond(String bookingId, bool accept) async {
    final listingRows = await client
        .from('kos_listings')
        .select('id')
        .eq('owner_id', client.auth.currentUser!.id);
    final listingIds = List<String>.from(
      listingRows.map((row) => row['id'] as String),
    );
    if (listingIds.isEmpty) throw StateError('Anda belum memiliki kos.');
    final result = await client
        .from('bookings')
        .update({'status': accept ? 'accepted' : 'rejected'})
        .eq('id', bookingId)
        .inFilter('listing_id', listingIds)
        .eq('status', 'pending')
        .select('id');
    if (result.isEmpty) {
      throw StateError(
        'Booking tidak berubah. Pastikan booking masih menunggu dan kebijakan RLS mengizinkan pemilik kos memperbarui status.',
      );
    }
  }
}

BookingRepository makeBookingRepository() => AppConfig.useMockData
    ? DemoBookingRepository()
    : SupabaseBookingRepository.create();
