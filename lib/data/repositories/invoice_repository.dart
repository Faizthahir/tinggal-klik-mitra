import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../../domain/models/invoice.dart';

abstract interface class InvoiceRepository {
  Future<List<Invoice>> listMine();
  Future<String> payOnline(String invoiceId);
  Future<Map<String, dynamic>> paymentMethods(Invoice invoice);
  Future<String> paymentQrUrl(String objectPath);
  Future<void> submitPaymentProof(
      Invoice invoice, Uint8List proof, String method);
}

class DemoInvoiceRepository implements InvoiceRepository {
  @override
  Future<List<Invoice>> listMine() async => [
        Invoice(
          id: 'demo-invoice-1',
          period: DateTime.now().toIso8601String(),
          dueAt: DateTime.now().add(const Duration(days: 5)).toIso8601String(),
          total: 850000,
          paidAmount: 0,
          status: 'belum_bayar',
        ),
      ];
  @override
  Future<String> payOnline(String invoiceId) async =>
      'Pembayaran demo untuk $invoiceId';
  @override
  Future<Map<String, dynamic>> paymentMethods(Invoice invoice) async => {
        'bank_name': 'Bank contoh',
        'bank_account_holder': 'Mitra Tinggal Klik',
        'bank_account_number': '1234567890',
      };
  @override
  Future<String> paymentQrUrl(String objectPath) async => '';
  @override
  Future<void> submitPaymentProof(
      Invoice invoice, Uint8List proof, String method) async {}
}

class SupabaseInvoiceRepository implements InvoiceRepository {
  SupabaseInvoiceRepository(this.client);
  final SupabaseClient client;
  factory SupabaseInvoiceRepository.create() =>
      SupabaseInvoiceRepository(Supabase.instance.client);
  @override
  Future<List<Invoice>> listMine() async => List<Map<String, dynamic>>.from(
        await _loadMyInvoices(),
      ).map(Invoice.fromJson).toList();

  Future<List<Map<String, dynamic>>> _loadMyInvoices() async {
    final customerId = client.auth.currentUser!.id;
    final rows = List<Map<String, dynamic>>.from(await client
        .from('invoices')
        .select(
            'id,booking_id,customer_id,amount,late_fee,paid_amount,status,due_at,created_at')
        .eq('customer_id', customerId)
        .order('due_at'));
    if (rows.isEmpty) return rows;

    final bookingIds = rows.map((row) => row['booking_id'] as String).toSet();
    final bookings = List<Map<String, dynamic>>.from(await client
        .from('bookings')
        .select('id,listing_id')
        .eq('customer_id', customerId)
        .inFilter('id', bookingIds.toList()));
    final listingIds =
        bookings.map((row) => row['listing_id'] as String).toSet();
    final listings = listingIds.isEmpty
        ? <Map<String, dynamic>>[]
        : List<Map<String, dynamic>>.from(await client
            .from('kos_listings')
            .select('id,owner_id')
            .inFilter('id', listingIds.toList()));
    final listingById = {
      for (final row in bookings) row['id']: row['listing_id']
    };
    final ownerByListing = {
      for (final row in listings) row['id']: row['owner_id']
    };
    return rows.map((invoice) {
      final listingId = listingById[invoice['booking_id']];
      return {
        ...invoice,
        'owner_id': ownerByListing[listingId] ?? '',
      };
    }).toList();
  }

  @override
  Future<String> payOnline(String invoiceId) async {
    final response = await client.functions.invoke(
      'create-midtrans-payment',
      body: {'invoice_id': invoiceId},
    );
    if (response.status >= 400) {
      throw Exception('Gateway pembayaran belum siap.');
    }
    return (response.data as Map<String, dynamic>)['redirect_url'] as String;
  }

  @override
  Future<Map<String, dynamic>> paymentMethods(Invoice invoice) async {
    if (invoice.ownerId.isEmpty) {
      throw Exception('Data Mitra untuk tagihan ini tidak tersedia.');
    }
    final row = await client
        .from('owner_payment_methods')
        .select(
            'bank_name,bank_account_holder,bank_account_number,wallet_provider,wallet_account_holder,wallet_account_number')
        .eq('owner_id', invoice.ownerId)
        .maybeSingle();
    final qr = await client
        .from('owner_payment_qr')
        .select('object_path')
        .eq('owner_id', invoice.ownerId)
        .maybeSingle();
    return {
      ...?row,
      'qris_path': qr?['object_path'],
    };
  }

  @override
  Future<String> paymentQrUrl(String objectPath) =>
      client.storage.from('payment-documents').createSignedUrl(objectPath, 300);

  @override
  Future<void> submitPaymentProof(
      Invoice invoice, Uint8List proof, String method) async {
    final uid = client.auth.currentUser!.id;
    if (invoice.bookingId.isEmpty || invoice.ownerId.isEmpty) {
      throw Exception('Data booking atau pemilik pada tagihan tidak tersedia.');
    }
    if (!const ['qris', 'bank_transfer', 'e_wallet'].contains(method)) {
      throw Exception('Metode pembayaran tidak dikenal.');
    }
    final path = '$uid/proof.${DateTime.now().microsecondsSinceEpoch}.jpg';
    await client.storage.from('payment-documents').uploadBinary(
          path,
          proof,
          fileOptions: const FileOptions(contentType: 'image/jpeg'),
        );
    try {
      await client.from('payment_submissions').insert({
        'invoice_id': invoice.id,
        'customer_id': uid,
        'payment_method': method,
        'proof_object_path': path,
        'status': 'pending',
      });
    } catch (_) {
      try {
        await client.storage.from('payment-documents').remove([path]);
      } catch (_) {}
      rethrow;
    }
  }
}

InvoiceRepository makeInvoiceRepository() => AppConfig.useMockData
    ? DemoInvoiceRepository()
    : SupabaseInvoiceRepository.create();
