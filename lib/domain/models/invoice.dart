class Invoice {
  const Invoice({
    required this.id,
    required this.period,
    required this.dueAt,
    required this.total,
    required this.paidAmount,
    required this.status,
    this.ownerId = '',
    this.bookingId = '',
    this.lateFee = 0,
  });
  final String id, period, dueAt, status, ownerId, bookingId;
  final int total, paidAmount, lateFee;
  int get remaining =>
      (total + lateFee - paidAmount).clamp(0, total + lateFee).toInt();
  factory Invoice.fromJson(Map<String, dynamic> json) => Invoice(
        id: json['id'] as String,
        period: (json['period_start'] ?? json['created_at'] ?? json['due_at'])
            as String,
        dueAt: json['due_at'] as String,
        total: ((json['total'] ?? json['amount']) as num).toInt(),
        paidAmount: (json['paid_amount'] as num?)?.toInt() ?? 0,
        status: json['status'] as String,
        ownerId: (json['owner_id'] as String?) ?? '',
        bookingId: (json['booking_id'] as String?) ?? '',
        lateFee: (json['late_fee'] as num?)?.toInt() ?? 0,
      );
}
