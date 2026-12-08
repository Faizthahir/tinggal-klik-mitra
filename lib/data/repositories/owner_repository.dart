import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';

List<Map<String, dynamic>> _asStringMapList(Iterable<dynamic> rows) => rows
    .map((row) => Map<String, dynamic>.from(row as Map))
    .toList(growable: false);

abstract interface class OwnerRepository {
  Future<List<Map<String, dynamic>>> listOwnerProperties();
  Future<List<Map<String, dynamic>>> listOwnerRooms();
  Future<List<Map<String, dynamic>>> listOwnerOccupants();
  Future<void> assignOwnerBookingToRoom({
    required String bookingId,
    required String roomId,
    DateTime? moveOut,
  });
  Future<List<Map<String, dynamic>>> listOwnerInvoices();
  Future<List<Map<String, dynamic>>> listOwnerInvoiceCandidates();
  Future<String> createOwnerInvoice({
    required String bookingId,
    required DateTime dueAt,
  });
  Future<List<Map<String, dynamic>>> listOwnerExpenses();
  Future<Map<String, int>> dashboardSummary();
  Future<bool> ownerVerified();
  Future<Map<String, dynamic>?> ownerVerificationRecord();
  Future<Map<String, dynamic>?> paymentSubmissionForInvoice(String invoiceId);
  Future<String> paymentProofUrl(String proofPath);
  Future<void> reviewPaymentSubmission({
    required String id,
    required bool approve,
    String? reason,
  });
  Future<void> markInvoicePaid(String invoiceId);
  Future<void> submitOwnerVerification({
    required String legalName,
    required String phone,
    required String bankName,
    required String accountHolder,
    required String accountNumber,
    Uint8List? ktpBytes,
    Uint8List? selfieBytes,
  });
  Future<Map<String, dynamic>?> paymentAccount();
  Future<List<Map<String, dynamic>>> pendingOwnerPaymentSubmissions();
  Future<void> saveOwnerPaymentMethods({
    required String bankName,
    required String bankAccountHolder,
    required String bankAccountNumber,
    required String walletProvider,
    required String walletAccountHolder,
    required String walletAccountNumber,
    Uint8List? qrisBytes,
  });
  Future<void> savePaymentAccount({
    required String bankName,
    required String accountName,
    required String accountNumber,
  });
  Future<void> createProperty({
    required String name,
    required String address,
    required String addressNote,
    required String description,
    required int monthlyPrice,
    required String gender,
    required double latitude,
    required double longitude,
    Uint8List? photoBytes,
  });
  Future<void> updateProperty({
    required String id,
    required String name,
    required String address,
    required String addressNote,
    required String description,
    required int monthlyPrice,
    required String gender,
    required double latitude,
    required double longitude,
    Uint8List? photoBytes,
  });
  Future<void> deleteProperty(String id);
  Future<void> createRoom({
    required String propertyId,
    required String label,
    required int monthlyPrice,
    int? dailyPrice,
    double? sizeSqm,
    List<String> facilities = const [],
  });
  Future<void> updateRoom({
    required String id,
    required String label,
    required int monthlyPrice,
    int? dailyPrice,
    double? sizeSqm,
    List<String> facilities = const [],
    required String status,
  });
  Future<void> releaseOwnerRoom(String roomId);
  Future<void> deleteRoom(String id);
  Future<void> addExpense({
    required String listingId,
    required String description,
    required int amount,
    required DateTime spentOn,
  });
}

class DemoOwnerRepository implements OwnerRepository {
  final List<Map<String, dynamic>> _demoExpenses = [];
  final List<Map<String, dynamic>> _demoRooms = [];
  final List<Map<String, dynamic>> _demoProperties = [
    {
      'id': 'demo-property-1',
      'name': 'Kos Demo Air Tawar',
      'status': 'demo',
      'address': 'Air Tawar, Padang',
      'rooms_total': 0,
      'rooms_available': 0,
    },
  ];
  @override
  Future<Map<String, int>> dashboardSummary() async => {'kos': 1, 'booking': 2};

  @override
  Future<List<Map<String, dynamic>>> listOwnerProperties() async =>
      List<Map<String, dynamic>>.from(_demoProperties);

  @override
  Future<List<Map<String, dynamic>>> listOwnerRooms() async => _demoRooms;

  @override
  Future<List<Map<String, dynamic>>> listOwnerOccupants() async => [];

  @override
  Future<void> assignOwnerBookingToRoom({
    required String bookingId,
    required String roomId,
    DateTime? moveOut,
  }) async {
    final index = _demoRooms.indexWhere((room) => room['id'] == roomId);
    if (index >= 0) {
      _demoRooms[index] = {..._demoRooms[index], 'status': 'occupied'};
    }
  }

  @override
  Future<List<Map<String, dynamic>>> listOwnerInvoices() async => [];

  @override
  Future<List<Map<String, dynamic>>> listOwnerInvoiceCandidates() async => [];

  @override
  Future<String> createOwnerInvoice({
    required String bookingId,
    required DateTime dueAt,
  }) async =>
      throw UnsupportedError('Pembuatan tagihan perlu koneksi Supabase.');

  @override
  Future<List<Map<String, dynamic>>> listOwnerExpenses() async => _demoExpenses;

  @override
  Future<bool> ownerVerified() async => false;

  @override
  Future<Map<String, dynamic>?> ownerVerificationRecord() async => null;

  @override
  Future<Map<String, dynamic>?> paymentSubmissionForInvoice(
          String invoiceId) async =>
      null;

  @override
  Future<String> paymentProofUrl(String proofPath) async => '';

  @override
  Future<void> reviewPaymentSubmission({
    required String id,
    required bool approve,
    String? reason,
  }) async =>
      throw UnsupportedError('Pemeriksaan pembayaran perlu koneksi Supabase.');

  @override
  Future<void> markInvoicePaid(String invoiceId) async =>
      throw UnsupportedError('Pembayaran tunai perlu koneksi Supabase.');

  @override
  Future<void> submitOwnerVerification({
    required String legalName,
    required String phone,
    required String bankName,
    required String accountHolder,
    required String accountNumber,
    Uint8List? ktpBytes,
    Uint8List? selfieBytes,
  }) async =>
      throw UnsupportedError('Verifikasi mitra perlu koneksi Supabase.');

  @override
  Future<Map<String, dynamic>?> paymentAccount() async => null;

  @override
  Future<List<Map<String, dynamic>>> pendingOwnerPaymentSubmissions() async =>
      [];

  @override
  Future<void> saveOwnerPaymentMethods({
    required String bankName,
    required String bankAccountHolder,
    required String bankAccountNumber,
    required String walletProvider,
    required String walletAccountHolder,
    required String walletAccountNumber,
    Uint8List? qrisBytes,
  }) async {}

  @override
  Future<void> savePaymentAccount({
    required String bankName,
    required String accountName,
    required String accountNumber,
  }) async {}

  @override
  Future<void> createProperty({
    required String name,
    required String address,
    required String addressNote,
    required String description,
    required int monthlyPrice,
    required String gender,
    required double latitude,
    required double longitude,
    Uint8List? photoBytes,
  }) async {}

  @override
  Future<void> updateProperty({
    required String id,
    required String name,
    required String address,
    required String addressNote,
    required String description,
    required int monthlyPrice,
    required String gender,
    required double latitude,
    required double longitude,
    Uint8List? photoBytes,
  }) async {}

  @override
  Future<void> deleteProperty(String id) async {
    _demoProperties.removeWhere((property) => property['id'] == id);
    _demoRooms.removeWhere((room) => room['listing_id'] == id);
  }

  @override
  Future<void> createRoom({
    required String propertyId,
    required String label,
    required int monthlyPrice,
    int? dailyPrice,
    double? sizeSqm,
    List<String> facilities = const [],
  }) async {
    _demoRooms.add({
      'id': 'demo-room-${DateTime.now().microsecondsSinceEpoch}',
      'listing_id': propertyId,
      'label': label,
      'monthly_price': monthlyPrice,
      'daily_price': dailyPrice,
      'status': 'available',
      'size_sqm': sizeSqm,
      'facilities': facilities,
    });
  }

  @override
  Future<void> updateRoom({
    required String id,
    required String label,
    required int monthlyPrice,
    int? dailyPrice,
    double? sizeSqm,
    List<String> facilities = const [],
    required String status,
  }) async {
    final index = _demoRooms.indexWhere((room) => room['id'] == id);
    if (index >= 0) {
      _demoRooms[index] = {
        ..._demoRooms[index],
        'label': label,
        'monthly_price': monthlyPrice,
        'daily_price': dailyPrice,
        'size_sqm': sizeSqm,
        'facilities': facilities,
        'status': status,
      };
    }
  }

  @override
  Future<void> releaseOwnerRoom(String roomId) async {
    final index = _demoRooms.indexWhere((room) => room['id'] == roomId);
    if (index >= 0) {
      _demoRooms[index] = {..._demoRooms[index], 'status': 'available'};
    }
  }

  @override
  Future<void> deleteRoom(String id) async {
    _demoRooms.removeWhere((room) => room['id'] == id);
  }

  @override
  Future<void> addExpense({
    required String listingId,
    required String description,
    required int amount,
    required DateTime spentOn,
  }) async {
    _demoExpenses.add({
      'id': 'demo-${DateTime.now().microsecondsSinceEpoch}',
      'listing_id': listingId,
      'description': description,
      'amount': amount,
      'spent_on': spentOn.toIso8601String(),
      'created_at': DateTime.now().toIso8601String(),
    });
  }
}

class SupabaseOwnerRepository implements OwnerRepository {
  SupabaseOwnerRepository(this.client);
  final SupabaseClient client;

  factory SupabaseOwnerRepository.create() =>
      SupabaseOwnerRepository(Supabase.instance.client);

  String get _userId => client.auth.currentUser!.id;

  Future<String> _uploadListingPhoto(Uint8List bytes) async {
    final path = '$_userId/${DateTime.now().microsecondsSinceEpoch}.jpg';
    await client.storage.from('kos-photos').uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
    return path;
  }

  @override
  Future<List<Map<String, dynamic>>> listOwnerProperties() async =>
      _asStringMapList(
        await client
            .from('kos_listings')
            .select(
              'id,name,address,address_note,photo_path,status,monthly_price,gender,rooms_total,rooms_available,latitude,longitude,description',
            )
            .eq('owner_id', _userId)
            .isFilter('deleted_at', null)
            .order('created_at', ascending: false),
      );

  @override
  Future<List<Map<String, dynamic>>> listOwnerRooms() async {
    final properties = await listOwnerProperties();
    final ids = List<String>.from(properties.map((row) => row['id'] as String));
    if (ids.isEmpty) return [];
    final names = {
      for (final row in properties) row['id'] as String: row['name'] as String,
    };
    List<dynamic> rooms;
    try {
      rooms = await client
          .from('kos_rooms')
          .select(
              'id,listing_id,label,monthly_price,daily_price,size_sqm,facilities,status')
          .inFilter('listing_id', ids)
          .order('monthly_price');
    } on PostgrestException catch (error) {
      if (_isMissingRoomMetadata(error)) {
        try {
          rooms = await client
              .from('kos_rooms')
              .select('id,listing_id,label,monthly_price,daily_price,status')
              .inFilter('listing_id', ids)
              .order('monthly_price');
        } on PostgrestException catch (dailyError) {
          if (!_isMissingDailyPrice(dailyError)) rethrow;
          rooms = await client
              .from('kos_rooms')
              .select('id,listing_id,label,monthly_price,status')
              .inFilter('listing_id', ids)
              .order('monthly_price');
        }
      } else if (_isMissingDailyPrice(error)) {
        rooms = await client
            .from('kos_rooms')
            .select('id,listing_id,label,monthly_price,status')
            .inFilter('listing_id', ids)
            .order('monthly_price');
      } else {
        rethrow;
      }
    }
    return _asStringMapList(rooms)
        .map((room) => <String, dynamic>{
              ...room,
              'daily_price': room['daily_price'],
              'listing_name': names[room['listing_id']],
            })
        .toList(growable: false);
  }

  bool _isMissingDailyPrice(PostgrestException error) =>
      (error.code == '42703' || error.code == 'PGRST204') &&
      '${error.message} ${error.details ?? ''}'.contains('daily_price');

  bool _isMissingRoomMetadata(PostgrestException error) =>
      (error.code == '42703' || error.code == 'PGRST204') &&
      ['size_sqm', 'facilities'].any(
        (column) => '${error.message} ${error.details ?? ''}'.contains(column),
      );

  Future<List<String>> _ownedListingIds() async {
    final rows =
        await client.from('kos_listings').select('id').eq('owner_id', _userId);
    return List<String>.from(rows.map((row) => row['id'] as String));
  }

  @override
  Future<List<Map<String, dynamic>>> listOwnerOccupants() async {
    final listings = await listOwnerProperties();
    if (listings.isEmpty) return [];
    final names = {
      for (final row in listings) row['id'] as String: row['name'] as String,
    };
    List<dynamic> rows;
    try {
      rows = await client
          .from('bookings')
          .select(
            'id,listing_id,customer_id,customer_name,move_in,move_out,room_id,status,kind,note,created_at',
          )
          .inFilter('listing_id', names.keys.toList())
          .inFilter('status', ['accepted', 'completed'])
          .eq('kind', 'booking')
          .order('move_in', ascending: false);
    } on PostgrestException catch (error) {
      final missingOccupantFields =
          (error.code == '42703' || error.code == 'PGRST204') &&
              ['move_out', 'room_id'].any(
                (column) =>
                    '${error.message} ${error.details ?? ''}'.contains(column),
              );
      if (!missingOccupantFields) rethrow;
      rows = await client
          .from('bookings')
          .select(
            'id,listing_id,customer_id,customer_name,move_in,status,kind,note,created_at',
          )
          .inFilter('listing_id', names.keys.toList())
          .inFilter('status', ['accepted', 'completed'])
          .eq('kind', 'booking')
          .order('move_in', ascending: false);
    }
    final rooms = await listOwnerRooms();
    final roomsById = {
      for (final room in rooms) room['id']?.toString(): room,
    };
    return _asStringMapList(rows).map((row) {
      final room = roomsById[row['room_id']?.toString()];
      final roomStatus = room?['status']?.toString();
      final roomWasVacated =
          row['status'] == 'accepted' && roomStatus == 'available';
      return <String, dynamic>{
        ...row,
        'listing_name': names[row['listing_id']],
        'room_label': room?['label']?.toString(),
        'room_status': roomStatus,
        // Treat the vacant room as the source of truth in case an older
        // client changed the room without closing its booking row.
        'occupancy_status': roomWasVacated ? 'completed' : row['status'],
      };
    }).toList(growable: false);
  }

  @override
  Future<void> assignOwnerBookingToRoom({
    required String bookingId,
    required String roomId,
    DateTime? moveOut,
  }) async {
    try {
      await client.rpc('assign_owner_booking_room', params: {
        'p_booking_id': bookingId,
        'p_room_id': roomId,
        'p_move_out': moveOut?.toIso8601String().split('T').first,
      });
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST202' ||
          '${error.message} ${error.details ?? ''}'
              .contains('assign_owner_booking_room')) {
        throw StateError(
          'Fitur penempatan penghuni belum aktif. Jalankan '
          'supabase/compat/owner_occupant_schedule.sql di Supabase SQL Editor.',
        );
      }
      rethrow;
    }
  }

  @override
  Future<List<Map<String, dynamic>>> listOwnerInvoices() async {
    final properties = await listOwnerProperties();
    final listingIds =
        List<String>.from(properties.map((row) => row['id'] as String));
    if (listingIds.isEmpty) return [];
    final listingNames = {
      for (final row in properties) row['id'] as String: row['name'] as String,
    };
    final addresses = {
      for (final row in properties)
        row['id'] as String: row['address']?.toString() ?? '',
    };
    List<dynamic> bookings;
    try {
      bookings = await client
          .from('bookings')
          .select('id,listing_id,customer_name,room_id')
          .inFilter('listing_id', listingIds);
    } on PostgrestException catch (error) {
      final missingRoomId =
          (error.code == '42703' || error.code == 'PGRST204') &&
              '${error.message} ${error.details ?? ''}'.contains('room_id');
      if (!missingRoomId) rethrow;
      bookings = await client
          .from('bookings')
          .select('id,listing_id,customer_name')
          .inFilter('listing_id', listingIds);
    }
    final bookingById = {
      for (final rawRow in bookings)
        (rawRow as Map)['id'] as String: Map<String, dynamic>.from(rawRow),
    };
    final rooms = await listOwnerRooms();
    final roomLabels = {
      for (final room in rooms)
        room['id']?.toString(): room['label']?.toString(),
    };
    final bookingIds = bookingById.keys.toList();
    if (bookingIds.isEmpty) return [];
    final invoices = await client
        .from('invoices')
        .select(
            'id,booking_id,customer_id,listing_name,amount,late_fee,paid_amount,status,due_at,created_at')
        .inFilter('booking_id', bookingIds)
        .order('created_at', ascending: false);
    final invoiceRows = _asStringMapList(invoices);
    final invoiceIds = invoiceRows
        .map((invoice) => invoice['id']?.toString())
        .whereType<String>()
        .toList(growable: false);
    final pendingSubmissions = invoiceIds.isEmpty
        ? <Map<String, dynamic>>[]
        : _asStringMapList(await client
            .from('payment_submissions')
            .select('id,invoice_id,payment_method,status,submitted_at')
            .inFilter('invoice_id', invoiceIds)
            .eq('status', 'pending')
            .order('submitted_at', ascending: false));
    final pendingByInvoice = <String, Map<String, dynamic>>{};
    for (final submission in pendingSubmissions) {
      final invoiceId = submission['invoice_id']?.toString();
      if (invoiceId != null) {
        pendingByInvoice.putIfAbsent(invoiceId, () => submission);
      }
    }
    return invoiceRows.map((invoice) {
      final booking = bookingById[invoice['booking_id']];
      final submission = pendingByInvoice[invoice['id']?.toString()];
      return <String, dynamic>{
        ...invoice,
        'payment_submission_id': submission?['id'],
        'payment_submission_status': submission?['status'],
        'payment_submitted_at': submission?['submitted_at'],
        'payment_method': submission?['payment_method'],
        'customer_name': booking?['customer_name'] ?? 'Penghuni',
        'room_label': roomLabels[booking?['room_id']?.toString()],
        'listing_id': booking?['listing_id'],
        'listing_name': invoice['listing_name'] ??
            listingNames[booking?['listing_id']] ??
            'Kos',
        'listing_address': addresses[booking?['listing_id']] ?? '',
      };
    }).toList(growable: false);
  }

  @override
  Future<List<Map<String, dynamic>>> listOwnerInvoiceCandidates() async {
    final properties = await listOwnerProperties();
    final listingIds =
        List<String>.from(properties.map((row) => row['id'] as String));
    if (listingIds.isEmpty) return [];
    final propertyById = {for (final row in properties) row['id']: row};
    final bookings = await client
        .from('bookings')
        .select('id,listing_id,customer_name,status,kind')
        .inFilter('listing_id', listingIds)
        .eq('status', 'accepted')
        .eq('kind', 'booking')
        .order('created_at', ascending: false);
    if (bookings.isEmpty) return [];
    final bookingIds =
        List<String>.from(bookings.map((row) => row['id'] as String));
    final existing = await client
        .from('invoices')
        .select('booking_id')
        .inFilter('booking_id', bookingIds);
    final invoicedIds =
        existing.map((row) => row['booking_id'] as String).toSet();
    return _asStringMapList(bookings)
        .where((booking) => !invoicedIds.contains(booking['id']))
        .map((booking) {
      final property = propertyById[booking['listing_id']] ?? {};
      return <String, dynamic>{
        ...booking,
        'listing_name': property['name'] ?? 'Kos',
        'amount': property['monthly_price'] ?? 0,
      };
    }).toList(growable: false);
  }

  @override
  Future<String> createOwnerInvoice({
    required String bookingId,
    required DateTime dueAt,
  }) async {
    final result = await client.rpc('create_owner_invoice', params: {
      'p_booking_id': bookingId,
      'p_due_at': dueAt.toUtc().toIso8601String(),
    });
    return result.toString();
  }

  @override
  Future<List<Map<String, dynamic>>> listOwnerExpenses() async {
    final listingIds = await _ownedListingIds();
    if (listingIds.isEmpty) return [];
    return _asStringMapList(
      await client
          .from('owner_expenses')
          .select('id,listing_id,description,amount,spent_on,created_at')
          .inFilter('listing_id', listingIds)
          .order('spent_on', ascending: false),
    );
  }

  @override
  Future<Map<String, int>> dashboardSummary() async {
    final listings = await listOwnerProperties();
    final ids = List<String>.from(listings.map((row) => row['id'] as String));
    final rooms = ids.isEmpty
        ? <Map<String, dynamic>>[]
        : _asStringMapList(
            await client
                .from('kos_rooms')
                .select('id,status')
                .inFilter('listing_id', ids),
          );
    final invoices = await listOwnerInvoices();
    final now = DateTime.now();
    final lateInvoices = invoices.where((invoice) {
      final due = DateTime.tryParse(invoice['due_at']?.toString() ?? '');
      return invoice['status'] == 'unpaid' && due != null && due.isBefore(now);
    });
    final incomeThisMonth = invoices.where((invoice) {
      final created =
          DateTime.tryParse(invoice['created_at']?.toString() ?? '');
      return invoice['status'] == 'paid' &&
          created != null &&
          created.year == now.year &&
          created.month == now.month;
    }).fold<int>(
        0, (sum, invoice) => sum + ((invoice['amount'] as num?)?.toInt() ?? 0));
    return {
      'Kamar terisi': rooms.where((r) => r['status'] == 'occupied').length,
      'Kamar kosong': rooms.where((r) => r['status'] == 'available').length,
      'Pemasukan bulan ini': incomeThisMonth,
      'Tagihan terlambat': lateInvoices.length,
    };
  }

  @override
  Future<bool> ownerVerified() async {
    final row = await client
        .from('profiles')
        .select('owner_verified')
        .eq('id', _userId)
        .single();
    return row['owner_verified'] == true;
  }

  @override
  Future<Map<String, dynamic>?> ownerVerificationRecord() async {
    final row = await client
        .from('owner_verifications')
        .select(
            'status,legal_name,phone,bank_name,account_holder,account_number,ktp_object_path,selfie_object_path,rejection_reason,review_note,created_at,updated_at')
        .eq('owner_id', _userId)
        .maybeSingle();
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  @override
  Future<Map<String, dynamic>?> paymentSubmissionForInvoice(
      String invoiceId) async {
    final row = await client
        .from('payment_submissions')
        .select(
            'id,invoice_id,method:payment_method,proof_path:proof_object_path,status,rejection_reason:owner_note,submitted_at')
        .eq('invoice_id', invoiceId)
        .order('submitted_at', ascending: false)
        .limit(1)
        .maybeSingle();
    return row == null ? null : Map<String, dynamic>.from(row);
  }

  @override
  Future<String> paymentProofUrl(String proofPath) async {
    try {
      return await client.storage
          .from('payment-documents')
          .createSignedUrl(proofPath, 300);
    } catch (newBucketError) {
      // Older records may still use the original private bucket.
      // New proof uploads always use payment-documents.
      try {
        return await client.storage
            .from('payment-proofs')
            .createSignedUrl(proofPath, 300);
      } catch (legacyBucketError) {
        throw StateError(
          'File bukti tidak ditemukan di bucket payment-documents maupun '
          'payment-proofs. Path database: "$proofPath". '
          'Error bucket baru: $newBucketError. '
          'Error bucket lama: $legacyBucketError.',
        );
      }
    }
  }

  @override
  Future<List<Map<String, dynamic>>> pendingOwnerPaymentSubmissions() async {
    final rows = await client.rpc('owner_pending_payment_submissions');
    return _asStringMapList(rows as Iterable<dynamic>);
  }

  @override
  Future<void> reviewPaymentSubmission({
    required String id,
    required bool approve,
    String? reason,
  }) async {
    await client.rpc('review_payment_submission', params: {
      'p_submission_id': id,
      'p_approve': approve,
      'p_note': reason,
    });
  }

  @override
  Future<void> markInvoicePaid(String invoiceId) async {
    await client.rpc('mark_owner_invoice_paid', params: {
      'p_invoice_id': invoiceId,
    });
  }

  @override
  Future<void> submitOwnerVerification({
    required String legalName,
    required String phone,
    required String bankName,
    required String accountHolder,
    required String accountNumber,
    Uint8List? ktpBytes,
    Uint8List? selfieBytes,
  }) async {
    final userId = _userId;
    Map<String, dynamic>? existing;
    try {
      final profile = await client
          .from('profiles')
          .select('role')
          .eq('id', userId)
          .maybeSingle();
      if (profile?['role'] != 'kos_owner') {
        throw StateError(
          'Profil Supabase akun ini harus memiliki role kos_owner sebelum '
          'mengirim dokumen verifikasi. Role saat ini: '
          '${profile?['role'] ?? 'profil tidak ditemukan'}.',
        );
      }
      // Check the destination table and path columns before uploading files.
      existing = await client
          .from('owner_verifications')
          .select('owner_id,status,ktp_object_path,selfie_object_path')
          .eq('owner_id', userId)
          .maybeSingle();
      if (existing == null) {
        throw StateError(
          'Data verifikasi draft belum dibuat untuk akun ini. Jalankan '
          'migration 014_mitra_ktp_verification_bucket.sql di Supabase.',
        );
      }
      final status = existing['status']?.toString();
      if (status != 'draft' && status != 'rejected') {
        throw StateError(
          'Data verifikasi hanya dapat diubah saat status draft atau ditolak.',
        );
      }
      final saved = await client
          .from('owner_verifications')
          .update({
            'legal_name': legalName.trim(),
            'phone': phone.trim(),
            'bank_name': bankName.trim(),
            'account_holder': accountHolder.trim(),
            'account_number': accountNumber.trim(),
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('owner_id', userId)
          .inFilter('status', ['draft', 'rejected'])
          .select('owner_id')
          .maybeSingle();
      if (saved == null) {
        throw StateError(
          'Data verifikasi tidak dapat diperbarui. Periksa status akun atau '
          'kebijakan akses Supabase.',
        );
      }
    } on PostgrestException catch (error) {
      final detail = '${error.message} ${error.details ?? ''}';
      if (error.code == '42P01' || detail.contains('owner_verifications')) {
        throw StateError(
          'Tabel/kolom verifikasi belum tersedia. Jalankan '
          'supabase/compat/014_mitra_ktp_verification_bucket.sql di Supabase SQL Editor. '
          'Detail: ${error.message}',
        );
      }
      rethrow;
    }
    final stamp = DateTime.now().microsecondsSinceEpoch;
    // Database CHECK constraints require `<owner_id>/ktp.%` and
    // `<owner_id>/selfie.%` (dot separator, not hyphen).
    var ktpPath = existing['ktp_object_path']?.toString();
    var selfiePath = existing['selfie_object_path']?.toString();
    final uploadedPaths = <String>[];
    var pathsSaved = false;
    try {
      final bucket = client.storage.from('ktp-verification');
      if (ktpBytes != null) {
        ktpPath = '$userId/ktp.$stamp.jpg';
        await bucket.uploadBinary(
          ktpPath,
          ktpBytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
        uploadedPaths.add(ktpPath);
      }
      if (selfieBytes != null) {
        selfiePath = '$userId/selfie.$stamp.jpg';
        await bucket.uploadBinary(
          selfiePath,
          selfieBytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
        uploadedPaths.add(selfiePath);
      }
      if (ktpPath == null || selfiePath == null) {
        throw StateError('Pilih foto KTP dan selfie terlebih dahulu.');
      }

      final pathsUpdated = await client
          .from('owner_verifications')
          .update({
            'ktp_object_path': ktpPath,
            'selfie_object_path': selfiePath,
            'updated_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('owner_id', userId)
          .inFilter('status', ['draft', 'rejected'])
          .select('owner_id')
          .maybeSingle();
      if (pathsUpdated == null) {
        throw StateError(
          'Path dokumen gagal disimpan. Pastikan status verifikasi masih '
          'draft atau ditolak.',
        );
      }
      pathsSaved = true;
      await client.rpc('submit_owner_verification');
    } catch (_) {
      // Keep uploaded objects once their paths are saved, even if the submit
      // RPC fails, so the owner can retry without losing the documents.
      if (!pathsSaved && uploadedPaths.isNotEmpty) {
        try {
          await client.storage.from('ktp-verification').remove(uploadedPaths);
        } catch (_) {
          // Preserve the original upload/database error.
        }
      }
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>?> paymentAccount() async {
    final row = await client
        .from('owner_payment_methods')
        .select(
            'bank_name,bank_account_holder,bank_account_number,wallet_provider,wallet_account_holder,wallet_account_number,updated_at')
        .eq('owner_id', _userId)
        .maybeSingle();
    if (row == null) return null;
    final qr = await client
        .from('owner_payment_qr')
        .select('object_path')
        .eq('owner_id', _userId)
        .maybeSingle();
    return {
      ...Map<String, dynamic>.from(row),
      'account_name': row['bank_account_holder'],
      'account_number': row['bank_account_number'],
      'qris_path': qr?['object_path'],
    };
  }

  @override
  Future<void> savePaymentAccount({
    required String bankName,
    required String accountName,
    required String accountNumber,
  }) async {
    await client.from('owner_payment_methods').upsert({
      'owner_id': _userId,
      'bank_name': bankName,
      'bank_account_holder': accountName.trim(),
      'bank_account_number': accountNumber.trim(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'owner_id');
  }

  @override
  Future<void> saveOwnerPaymentMethods({
    required String bankName,
    required String bankAccountHolder,
    required String bankAccountNumber,
    required String walletProvider,
    required String walletAccountHolder,
    required String walletAccountNumber,
    Uint8List? qrisBytes,
  }) async {
    final userId = _userId;
    String? uploadedPath;
    if (qrisBytes != null) {
      final stamp = DateTime.now().microsecondsSinceEpoch;
      uploadedPath = '$userId/qr.$stamp.jpg';
      await client.storage.from('payment-documents').uploadBinary(
            uploadedPath,
            qrisBytes,
            fileOptions: const FileOptions(
              contentType: 'image/jpeg',
              upsert: true,
            ),
          );
    }
    try {
      await client.from('owner_payment_methods').upsert({
        'owner_id': userId,
        'bank_name': bankName.trim().isEmpty ? null : bankName.trim(),
        'bank_account_holder':
            bankAccountHolder.trim().isEmpty ? null : bankAccountHolder.trim(),
        'bank_account_number':
            bankAccountNumber.trim().isEmpty ? null : bankAccountNumber.trim(),
        'wallet_provider':
            walletProvider.trim().isEmpty ? null : walletProvider.trim(),
        'wallet_account_holder': walletAccountHolder.trim().isEmpty
            ? null
            : walletAccountHolder.trim(),
        'wallet_account_number': walletAccountNumber.trim().isEmpty
            ? null
            : walletAccountNumber.trim(),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }, onConflict: 'owner_id');
      if (uploadedPath != null) {
        await client.from('owner_payment_qr').upsert({
          'owner_id': userId,
          'object_path': uploadedPath,
        }, onConflict: 'owner_id');
      }
    } catch (_) {
      if (uploadedPath != null) {
        try {
          await client.storage.from('payment-documents').remove([uploadedPath]);
        } catch (_) {}
      }
      rethrow;
    }
  }

  @override
  Future<void> createProperty({
    required String name,
    required String address,
    required String addressNote,
    required String description,
    required int monthlyPrice,
    required String gender,
    required double latitude,
    required double longitude,
    Uint8List? photoBytes,
  }) async {
    final profile = await client
        .from('profiles')
        .select('display_name')
        .eq('id', _userId)
        .single();
    String? photoPath;
    if (photoBytes != null) photoPath = await _uploadListingPhoto(photoBytes);
    try {
      await client.from('kos_listings').insert({
        'owner_id': _userId,
        'owner_name': profile['display_name'] ?? 'Pemilik kos',
        'name': name,
        'address': address,
        'address_note': addressNote,
        'photo_path': photoPath,
        'description': description,
        'monthly_price': monthlyPrice,
        'gender': gender,
        'latitude': latitude,
        'longitude': longitude,
        'amenities': <String>[],
        'status': 'pending',
      });
    } catch (_) {
      if (photoPath != null) {
        try {
          await client.storage.from('kos-photos').remove([photoPath]);
        } catch (_) {}
      }
      rethrow;
    }
  }

  @override
  Future<void> createRoom({
    required String propertyId,
    required String label,
    required int monthlyPrice,
    int? dailyPrice,
    double? sizeSqm,
    List<String> facilities = const [],
  }) async {
    final room = <String, dynamic>{
      'listing_id': propertyId,
      'label': label,
      'monthly_price': monthlyPrice,
      'status': 'available',
      'size_sqm': sizeSqm,
      'facilities': facilities,
    };
    if (dailyPrice != null) room['daily_price'] = dailyPrice;

    // Prevent retrying an insert that may have committed before a network
    // response was lost from creating a duplicate room.
    final existing = await client
        .from('kos_rooms')
        .select('id')
        .eq('listing_id', propertyId)
        .eq('label', label)
        .limit(1)
        .maybeSingle();
    if (existing != null) {
      throw StateError('Nomor atau nama kamar tersebut sudah digunakan.');
    }
    try {
      await client.from('kos_rooms').insert(room).select('id').single();
    } on PostgrestException catch (error) {
      // Confirm whether Postgres committed the insert before the response was
      // interrupted. If it did, report success and avoid a duplicate retry.
      try {
        final committed = await client
            .from('kos_rooms')
            .select('id')
            .eq('listing_id', propertyId)
            .eq('label', label)
            .eq('monthly_price', monthlyPrice)
            .limit(1)
            .maybeSingle();
        if (committed != null) return;
      } catch (_) {
        // Preserve the insert error if confirmation also fails.
      }
      if (_isMissingRoomMetadata(error)) {
        throw StateError(
          'Kolom tipe, ukuran, dan fasilitas kamar belum ada. Jalankan '
          'supabase/compat/owner_design_features.sql di Supabase SQL Editor.',
        );
      }
      if (_isMissingDailyPrice(error) && dailyPrice != null) {
        throw StateError(
          'Kolom harga harian belum ada di Supabase. Jalankan SQL '
          'supabase/compat/mitra_rooms_invoices.sql, atau kosongkan harga harian.',
        );
      }
      rethrow;
    } catch (error, stackTrace) {
      // Socket/timeout errors are ambiguous: the server may already have
      // committed the insert. Verify before showing a failure to the user.
      try {
        final committed = await client
            .from('kos_rooms')
            .select('id')
            .eq('listing_id', propertyId)
            .eq('label', label)
            .eq('monthly_price', monthlyPrice)
            .limit(1)
            .maybeSingle();
        if (committed != null) return;
      } catch (_) {
        // Preserve the original connection error.
      }
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  @override
  Future<void> updateProperty({
    required String id,
    required String name,
    required String address,
    required String addressNote,
    required String description,
    required int monthlyPrice,
    required String gender,
    required double latitude,
    required double longitude,
    Uint8List? photoBytes,
  }) async {
    final old = await client
        .from('kos_listings')
        .select('photo_path')
        .eq('id', id)
        .eq('owner_id', _userId)
        .maybeSingle();
    if (old == null) {
      throw StateError('Kos tidak ditemukan atau bukan milik akun ini.');
    }
    final photoPath = photoBytes == null
        ? old['photo_path'] as String?
        : await _uploadListingPhoto(photoBytes);
    try {
      final updated = await client
          .from('kos_listings')
          .update({
            'name': name,
            'address': address,
            'address_note': addressNote,
            'photo_path': photoPath,
            'description': description,
            'monthly_price': monthlyPrice,
            'gender': gender,
            'latitude': latitude,
            'longitude': longitude,
          })
          .eq('id', id)
          .eq('owner_id', _userId)
          .select('id');
      if (updated.isEmpty) {
        throw StateError(
            'Kos tidak ditemukan atau perubahan ditolak oleh RLS.');
      }
    } catch (_) {
      if (photoBytes != null) {
        try {
          await client.storage.from('kos-photos').remove([photoPath!]);
        } catch (_) {}
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteProperty(String id) async {
    await client.rpc('archive_owner_listing', params: {
      'p_listing_id': id,
    });
  }

  @override
  Future<void> updateRoom({
    required String id,
    required String label,
    required int monthlyPrice,
    int? dailyPrice,
    double? sizeSqm,
    List<String> facilities = const [],
    required String status,
  }) async {
    final updated = await client
        .from('kos_rooms')
        .update({
          'label': label,
          'monthly_price': monthlyPrice,
          'daily_price': dailyPrice,
          'size_sqm': sizeSqm,
          'facilities': facilities,
          'status': status,
        })
        .eq('id', id)
        .select('id');
    if (updated.isEmpty) {
      throw StateError(
          'Kamar tidak ditemukan atau perubahan ditolak oleh RLS.');
    }
  }

  @override
  Future<void> releaseOwnerRoom(String roomId) async {
    try {
      await client.rpc('release_owner_room', params: {
        'p_room_id': roomId,
      });
    } on PostgrestException catch (error) {
      if (error.code == 'PGRST202' ||
          '${error.message} ${error.details ?? ''}'
              .contains('release_owner_room')) {
        throw StateError(
          'Fitur melepas penghuni belum aktif. Jalankan '
          'supabase/compat/021_release_owner_room.sql di Supabase SQL Editor.',
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> deleteRoom(String id) async {
    final deleted =
        await client.from('kos_rooms').delete().eq('id', id).select('id');
    if (deleted.isEmpty) {
      throw StateError(
          'Kamar tidak ditemukan atau penghapusan ditolak oleh RLS.');
    }
  }

  @override
  Future<void> addExpense({
    required String listingId,
    required String description,
    required int amount,
    required DateTime spentOn,
  }) async {
    await client.from('owner_expenses').insert({
      'listing_id': listingId,
      'description': description,
      'amount': amount,
      'spent_on': spentOn.toIso8601String().split('T').first,
    });
  }
}

OwnerRepository makeOwnerRepository() => AppConfig.useMockData
    ? DemoOwnerRepository()
    : SupabaseOwnerRepository.create();
