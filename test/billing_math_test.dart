import 'package:flutter_test/flutter_test.dart';
import 'package:tinggal_klik_mitra/domain/services/billing_math.dart';

void main() {
  group('BillingMath', () {
    test('fixed daily fine observes grace days and maximum', () {
      expect(
        BillingMath.lateFee(
          principal: 500000,
          daysLate: 2,
          graceDays: 2,
          value: 10000,
          percent: false,
          maxFee: 50000,
        ),
        0,
      );
      expect(
        BillingMath.lateFee(
          principal: 500000,
          daysLate: 10,
          graceDays: 2,
          value: 10000,
          percent: false,
          maxFee: 50000,
        ),
        50000,
      );
    });
    test('percentage fine is calculated from principal', () {
      expect(
        BillingMath.lateFee(
          principal: 1000000,
          daysLate: 3,
          graceDays: 1,
          value: 1,
          percent: true,
          maxFee: 0,
        ),
        20000,
      );
    });
    test('discount cannot exceed subtotal', () {
      expect(
        BillingMath.discount(subtotal: 25000, value: 50000, percent: false),
        25000,
      );
      expect(
        BillingMath.discount(subtotal: 200000, value: 10, percent: true),
        20000,
      );
    });
  });
}
