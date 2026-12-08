class DashboardMonthData {
  const DashboardMonthData({
    required this.label,
    required this.occupiedRooms,
    required this.availableRooms,
    required this.income,
    required this.overdueInvoices,
    required this.revenue,
  });

  final String label;
  final int occupiedRooms;
  final int availableRooms;
  final int income;
  final int overdueInvoices;
  final List<int> revenue;
}

class DashboardDueItem {
  const DashboardDueItem({
    required this.tenant,
    required this.room,
    required this.dueDate,
    required this.amount,
    required this.status,
  });

  final String tenant;
  final String room;
  final String dueDate;
  final int amount;
  final String status;
}
