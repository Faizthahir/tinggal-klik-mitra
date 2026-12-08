class BillingMath {
  const BillingMath._();

  /// Returns integer Rupiah after applying a fixed or percentage daily late fee.
  static int lateFee({
    required int principal,
    required int daysLate,
    required int graceDays,
    required int value,
    required bool percent,
    required int maxFee,
  }) {
    final chargeableDays = daysLate - graceDays;
    if (principal <= 0 || chargeableDays <= 0 || value <= 0) return 0;
    final daily = percent ? (principal * value / 100).round() : value;
    final fee = daily * chargeableDays;
    return maxFee > 0 && fee > maxFee ? maxFee : fee;
  }

  static int discount({
    required int subtotal,
    required int value,
    required bool percent,
  }) {
    if (subtotal <= 0 || value <= 0) return 0;
    final result = percent ? (subtotal * value / 100).round() : value;
    return result > subtotal ? subtotal : result;
  }
}
