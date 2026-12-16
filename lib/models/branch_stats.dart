class BranchStats {
  final double totalSales;
  final int totalOrders;
  final double avgOrder;
  final int totalStaff;
  final int activeShifts;
  final int staffOnBreak;
  final List<HourlySales> hourly;

  BranchStats({
    required this.totalSales,
    required this.totalOrders,
    required this.avgOrder,
    required this.totalStaff,
    required this.activeShifts,
    required this.staffOnBreak,
    required this.hourly,
  });

  factory BranchStats.fromJson(Map<String, dynamic> j) => BranchStats(
    totalSales: ((j['total_sales'] ?? 0) as num).toDouble(),
    totalOrders: (j['total_orders'] ?? 0) as int,
    avgOrder: ((j['avg_order'] ?? 0) as num).toDouble(),
    totalStaff: (j['total_staff'] ?? 0) as int,
    activeShifts: (j['active_shifts'] ?? 0) as int,
    staffOnBreak: (j['staff_on_break'] ?? 0) as int,
    hourly: ((j['hourly'] as List?) ?? [])
        .map((h) => HourlySales.fromJson(h as Map<String, dynamic>))
        .toList(),
  );
}

class HourlySales {
  final String hour;
  final int orders;
  final double sales;

  HourlySales({required this.hour, required this.orders, required this.sales});

  factory HourlySales.fromJson(Map<String, dynamic> j) => HourlySales(
    hour: (j['hour'] ?? '') as String,
    orders: (j['orders'] ?? 0) as int,
    sales: ((j['sales'] ?? 0) as num).toDouble(),
  );
}