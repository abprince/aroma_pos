import 'staff_summary.dart';

class StaffDetail {
  final StaffSummary staff;
  final List<DailySummary> last7Days;
  final List<Map<String, dynamic>> recentOrders;
  final List<Map<String, dynamic>> todayBreaks;

  StaffDetail({
    required this.staff,
    required this.last7Days,
    required this.recentOrders,
    required this.todayBreaks,
  });

  factory StaffDetail.fromJson(Map<String, dynamic> j) => StaffDetail(
    staff: StaffSummary.fromJson(j['staff'] as Map<String, dynamic>),
    last7Days: ((j['last_7_days'] as List?) ?? [])
        .map((d) => DailySummary.fromJson(d as Map<String, dynamic>))
        .toList(),
    recentOrders: ((j['recent_orders'] as List?) ?? [])
        .cast<Map<String, dynamic>>(),
    todayBreaks: ((j['today_breaks'] as List?) ?? [])
        .cast<Map<String, dynamic>>(),
  );
}

class DailySummary {
  final String date;
  final int shiftsCount;
  final int orders;
  final double sales;
  final int workedSeconds;
  final String workedHuman;
  final int breakSeconds;
  final String breakHuman;

  DailySummary({
    required this.date,
    required this.shiftsCount,
    required this.orders,
    required this.sales,
    required this.workedSeconds,
    required this.workedHuman,
    required this.breakSeconds,
    required this.breakHuman,
  });

  factory DailySummary.fromJson(Map<String, dynamic> j) => DailySummary(
    date: (j['date'] ?? '') as String,
    shiftsCount: (j['shifts_count'] ?? 0) as int,
    orders: (j['orders'] ?? 0) as int,
    sales: ((j['sales'] ?? 0) as num).toDouble(),
    workedSeconds: (j['worked_seconds'] ?? 0) as int,
    workedHuman: (j['worked_human'] ?? '0h 00m') as String,
    breakSeconds: (j['break_seconds'] ?? 0) as int,
    breakHuman: (j['break_human'] ?? '0h 00m') as String,
  );
}