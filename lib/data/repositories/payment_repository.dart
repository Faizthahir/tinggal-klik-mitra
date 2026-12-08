import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';

abstract interface class PaymentRepository {
  Future<String> createPayment({
    required String bookingId,
    required int amount,
  });
}

class DemoPaymentRepository implements PaymentRepository {
  @override
  Future<String> createPayment({
    required String bookingId,
    required int amount,
  }) async => 'demo-payment-${DateTime.now().millisecondsSinceEpoch}';
}

class SupabasePaymentRepository implements PaymentRepository {
  SupabasePaymentRepository(this.client);
  final SupabaseClient client;
  factory SupabasePaymentRepository.create() =>
      SupabasePaymentRepository(Supabase.instance.client);
  @override
  Future<String> createPayment({
    required String bookingId,
    required int amount,
  }) async {
    final response = await client.functions.invoke(
      'create-midtrans-payment',
      body: {'booking_id': bookingId},
    );
    if (response.status >= 400) throw Exception('Pembayaran gagal dibuat.');
    return (response.data as Map<String, dynamic>)['redirect_url'] as String;
  }
}

PaymentRepository makePaymentRepository() => AppConfig.useMockData
    ? DemoPaymentRepository()
    : SupabasePaymentRepository.create();
