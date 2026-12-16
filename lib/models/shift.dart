class Shift {
  final int id;
  final String openedAt;
  final String? closedAt;

  Shift({required this.id, required this.openedAt, this.closedAt});

  factory Shift.fromJson(Map<String, dynamic> j) => Shift(
    id: j['id'] as int,
    openedAt: j['opened_at'] as String? ?? '',
    closedAt: j['closed_at'] as String?,
  );
}

class ShiftStats {
  final int ordersCount;
  final double totalSales;
  final double cashTotal;
  final double cardTotal;
  final double onlineTotal;
  final int durationSeconds;
  final String durationHuman;
  final int breakTotalSeconds;
  final String breakTotalHuman;
  final int breakCount;
  final int workedSeconds;
  final String workedHuman;

  ShiftStats({
    required this.ordersCount,
    required this.totalSales,
    required this.cashTotal,
    required this.cardTotal,
    required this.onlineTotal,
    this.durationSeconds = 0,
    this.durationHuman = '0h 00m',
    this.breakTotalSeconds = 0,
    this.breakTotalHuman = '0h 00m',
    this.breakCount = 0,
    this.workedSeconds = 0,
    this.workedHuman = '0h 00m',
  });

  factory ShiftStats.fromJson(Map<String, dynamic> j) => ShiftStats(
    ordersCount: j['orders_count'] as int? ?? 0,
    totalSales: double.tryParse('${j['total_sales']}') ?? 0,
    cashTotal: double.tryParse('${j['cash_total']}') ?? 0,
    cardTotal: double.tryParse('${j['card_total']}') ?? 0,
    onlineTotal: double.tryParse('${j['online_total']}') ?? 0,
    durationSeconds: j['duration_seconds'] as int? ?? 0,
    durationHuman: j['duration_human'] as String? ?? '0h 00m',
    breakTotalSeconds: j['break_total_seconds'] as int? ?? 0,
    breakTotalHuman: j['break_total_human'] as String? ?? '0h 00m',
    breakCount: j['break_count'] as int? ?? 0,
    workedSeconds: j['worked_seconds'] as int? ?? 0,
    workedHuman: j['worked_human'] as String? ?? '0h 00m',
  );
}

class TodayStats {
  final int ordersCount;
  final double totalSales;
  final double avgOrder;

  TodayStats({
    required this.ordersCount,
    required this.totalSales,
    required this.avgOrder,
  });

  factory TodayStats.fromJson(Map<String, dynamic> j) => TodayStats(
    ordersCount: j['orders_count'] as int? ?? 0,
    totalSales: double.tryParse('${j['total_sales']}') ?? 0,
    avgOrder: double.tryParse('${j['avg_order']}') ?? 0,
  );
}