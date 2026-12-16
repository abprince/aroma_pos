class StaffSummary {
  final int userId;
  final String username;
  final String fullName;
  final String role;
  final String roleCategory;
  final int posEnabled;
  final String? email;
  final String status; // on_shift | on_break | off_shift
  final int? currentShiftId;
  final String? shiftOpenedAt;
  final bool currentlyOnBreak;
  final String? currentBreakStartedAt;
  final int todayOrders;
  final double todaySales;
  final int todayWorkedSeconds;
  final String todayWorkedHuman;
  final int todayBreakSeconds;
  final String todayBreakHuman;
  final String? employeeUid;
  final String? phone;
  final String? dateOfJoining;
  final String? jobTitle;
  final String? department;
  final String? avatarUrl;

  StaffSummary({
    required this.userId,
    required this.username,
    required this.fullName,
    required this.role,
    required this.roleCategory,
    required this.posEnabled,
    this.email,
    required this.status,
    this.currentShiftId,
    this.shiftOpenedAt,
    required this.currentlyOnBreak,
    this.currentBreakStartedAt,
    required this.todayOrders,
    required this.todaySales,
    required this.todayWorkedSeconds,
    required this.todayWorkedHuman,
    required this.todayBreakSeconds,
    required this.todayBreakHuman,
    this.employeeUid,
    this.phone,
    this.dateOfJoining,
    this.jobTitle,
    this.department,
    this.avatarUrl,
  });

  factory StaffSummary.fromJson(Map<String, dynamic> j) => StaffSummary(
    userId: (j['user_id'] ?? 0) as int,
    username: (j['username'] ?? '') as String,
    fullName: (j['full_name'] ?? '') as String,
    role: (j['role'] ?? '') as String,
    roleCategory: (j['role_category'] ?? 'staff') as String,
    posEnabled: (j['pos_enabled'] ?? 0) as int,
    email: j['email'] as String?,
    status: (j['status'] ?? 'off_shift') as String,
    currentShiftId: j['current_shift_id'] as int?,
    shiftOpenedAt: j['shift_opened_at'] as String?,
    currentlyOnBreak: (j['currently_on_break'] ?? false) as bool,
    currentBreakStartedAt: j['current_break_started_at'] as String?,
    todayOrders: (j['today_orders'] ?? 0) as int,
    todaySales: ((j['today_sales'] ?? 0) as num).toDouble(),
    todayWorkedSeconds: (j['today_worked_seconds'] ?? 0) as int,
    todayWorkedHuman: (j['today_worked_human'] ?? '0h 00m') as String,
    todayBreakSeconds: (j['today_break_seconds'] ?? 0) as int,
    todayBreakHuman: (j['today_break_human'] ?? '0h 00m') as String,
    employeeUid: j['employee_uid'] as String?,
    phone: j['phone'] as String?,
    dateOfJoining: j['date_of_joining'] as String?,
    jobTitle: j['job_title'] as String?,
    department: j['department'] as String?,
    avatarUrl: j['avatar_url'] as String?,
  );
}