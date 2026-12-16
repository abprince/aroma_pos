
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

import '../../config/theme.dart';
import '../../services/api_client.dart';
import '../../services/auth_service.dart';
import '../../models/shift.dart';
import '../../utils/role_utils.dart';
import '../../utils/time_utils.dart';
import '../../widgets/user_avatar.dart';
import 'pin_entry_screen.dart';
import 'today_activity_screen.dart';
import '../pos/pos_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  TodayStats? _stats;
  Map<String, dynamic>? _myState;
  bool _loadingStats = true;
  bool _endingBreak = false;

  static const Color _background = AppColors.bgGray;
  static const Color _muted = AppColors.textMuted;
  static const Color _ink = AppColors.textDark;
  static const Color _line = AppColors.borderLight;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadAll();
    });
  }

  Future<void> _loadAll() async {
    await Future.wait([
      _loadStats(),
      _loadMyState(),
      context.read<AuthService>().refreshShiftState(),
    ]);
  }

  Future<void> _loadStats() async {
    try {
      final res = await ApiClient().statsToday();
      if (mounted) {
        setState(() {
          _stats = TodayStats.fromJson(res['stats'] as Map<String, dynamic>);
          _loadingStats = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingStats = false);
    }
  }

  Future<void> _loadMyState() async {
    try {
      final res = await ApiClient().myTodayStats();
      if (mounted) {
        setState(() {
          _myState = (res['stats'] as Map<String, dynamic>?) ?? {};
        });
      }
    } catch (_) {}
  }

  Future<void> _openPos() async {
    final unlocked = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const PinEntryScreen()),
    );
    if (unlocked == true && mounted) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PosScreen()),
      );
      Future.delayed(const Duration(seconds: 1), _loadAll);
    }
  }

  Future<void> _endBreakAndOpenPos() async {
    setState(() => _endingBreak = true);
    try {
      final unlocked = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const PinEntryScreen()),
      );
      if (unlocked != true) return;

      if (!mounted) return;
      await context.read<AuthService>().endBreak();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Break ended — welcome back'),
          backgroundColor: AppColors.success,
          duration: Duration(seconds: 2),
        ),
      );
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const PosScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _endingBreak = false);
    }
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
        ),
        title: const Text('Logout?'),
        content: const Text('You will need to sign in again.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    if (!mounted) return;

    Navigator.of(context).popUntil((route) => route.isFirst);

    if (!mounted) return;
    await context.read<AuthService>().logout();
  }

  Future<void> _printLastShift(int shiftId) async {
    try {
      await ApiClient().shiftPrintSummary(shiftId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Shift summary sent to printer'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final user = auth.user;
    final hasActiveShift = auth.shiftOpenedAt != null;
    final onBreak = auth.onBreak;

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 64,
        titleSpacing: 18,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primary, AppColors.primaryLight],
                ),
                borderRadius: BorderRadius.circular(11),
              ),
              child: const Icon(
                Icons.restaurant_menu_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 11),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'AROMA',
                  style: TextStyle(
                    color: AppColors.textDark,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.1,
                    height: 1.1,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'POINT OF SALE',
                  style: TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 8,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.3,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          _appBarAction(
            icon: Icons.refresh_rounded,
            tooltip: 'Refresh',
            onPressed: _loadAll,
          ),
          _appBarAction(
            icon: Icons.logout_rounded,
            tooltip: 'Logout',
            onPressed: _logout,
          ),
          const SizedBox(width: 9),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _loadAll,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final horizontalPadding =
              constraints.maxWidth > 700 ? 28.0 : 16.0;

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  18,
                  horizontalPadding,
                  32,
                ),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 820),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (user != null) _buildProfileCard(user),

                          const SizedBox(height: 21),

                          _buildSectionHeading(
                            'BUSINESS OVERVIEW',
                            'Today at a glance',
                            icon: Icons.insights_rounded,
                          ),
                          const SizedBox(height: 11),

                          _buildActivityCard(),

                          const SizedBox(height: 21),

                          if (onBreak)
                            _buildBreakBanner(auth)
                          else if (hasActiveShift)
                            _buildActiveShiftBanner(auth),

                          if (onBreak || hasActiveShift)
                            const SizedBox(height: 17),

                          _buildPosCard(
                            hasActiveShift,
                            auth.shiftOpenedAt,
                          ),

                          if (auth.lastClosedShiftId != null) ...[
                            const SizedBox(height: 15),
                            _buildPrintLastShiftCard(
                              auth.lastClosedShiftId!,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _appBarAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon, size: 20),
      color: AppColors.textMuted,
    );
  }

  Widget _buildProfileCard(user) {
    final s = _myState ?? {};
    final worked = s['today_worked_human'] as String? ?? '0h 00m';
    final breakDur = s['today_break_human'] as String? ?? '0h 00m';
    final orders = s['today_orders'] ?? 0;
    final sales = (s['today_sales'] as num?)?.toDouble() ?? 0.0;
    final uid = s['employee_uid'] as String? ?? '';
    final fmt = NumberFormat('#,##0.00');

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _line),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.055),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(18, 19, 18, 18),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppColors.primary,
                  AppColors.primaryLight,
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.vertical(
                top: Radius.circular(21),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.65),
                      width: 1.5,
                    ),
                  ),
                  child: UserAvatar(
                    imageUrl: user.avatarUrl,
                    name: user.fullName,
                    size: 55,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        RoleUtils.displayName(user.role),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.92),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        user.branchName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.78),
                          fontSize: 10.5,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.18),
                    ),
                  ),
                  child: const Icon(
                    Icons.verified_user_outlined,
                    color: Colors.white,
                    size: 21,
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(15, 14, 15, 15),
            child: Column(
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'MY PERFORMANCE',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 9,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 1.15,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.calendar_month_rounded,
                            color: AppColors.primary,
                            size: 12,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            DateFormat('d MMM yyyy').format(DateTime.now()),
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 9.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (uid.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.badge_outlined,
                          color: _muted,
                          size: 12,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          uid,
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 13),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxWidth < 390;

                    final stats = [
                      _performanceStat(
                        Icons.schedule_rounded,
                        worked,
                        'WORKED',
                        const Color(0xFF4169B2),
                      ),
                      _performanceStat(
                        Icons.coffee_rounded,
                        breakDur,
                        'BREAK',
                        const Color(0xFFD18B35),
                      ),
                      _performanceStat(
                        Icons.receipt_long_rounded,
                        '$orders',
                        'ORDERS',
                        const Color(0xFF168A73),
                      ),
                      _performanceStat(
                        Icons.account_balance_wallet_rounded,
                        'AED ${fmt.format(sales)}',
                        'SALES',
                        const Color(0xFF7655B7),
                      ),
                    ];

                    if (compact) {
                      return Column(
                        children: [
                          Row(
                            children: [
                              Expanded(child: stats[0]),
                              _performanceDivider(),
                              Expanded(child: stats[1]),
                            ],
                          ),
                          const SizedBox(height: 13),
                          Container(height: 1, color: _line),
                          const SizedBox(height: 13),
                          Row(
                            children: [
                              Expanded(child: stats[2]),
                              _performanceDivider(),
                              Expanded(child: stats[3]),
                            ],
                          ),
                        ],
                      );
                    }

                    return Row(
                      children: [
                        Expanded(child: stats[0]),
                        _performanceDivider(),
                        Expanded(child: stats[1]),
                        _performanceDivider(),
                        Expanded(child: stats[2]),
                        _performanceDivider(),
                        Expanded(child: stats[3]),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _performanceStat(
      IconData icon,
      String value,
      String label,
      Color color,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 31,
            height: 31,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 17),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.3,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              color: _muted,
              fontSize: 8.5,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.7,
            ),
          ),
        ],
      ),
    );
  }

  Widget _performanceDivider() {
    return Container(
      height: 43,
      width: 1,
      margin: const EdgeInsets.symmetric(horizontal: 5),
      color: _line,
    );
  }

  Widget _buildSectionHeading(
      String eyebrow,
      String title, {
        required IconData icon,
      }) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.09),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(
            icon,
            color: AppColors.primary,
            size: 17,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                style: const TextStyle(
                  color: _muted,
                  fontSize: 8,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.1,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                title,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildActivityCard() {
    final fmt = NumberFormat('#,##0.00');

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => const TodayActivityScreen(),
            ),
          );
        },
        borderRadius: BorderRadius.circular(19),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(19),
            border: Border.all(color: _line),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.035),
                blurRadius: 16,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Your daily numbers',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.today_rounded,
                          color: AppColors.primary,
                          size: 12,
                        ),
                        SizedBox(width: 5),
                        Text(
                          'TODAY',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 17),
              if (_loadingStats)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 15),
                  child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: _activityMetric(
                        'ORDERS',
                        '${_stats?.ordersCount ?? 0}',
                        Icons.receipt_long_rounded,
                        const Color(0xFF4169B2),
                      ),
                    ),
                    _activityMetricDivider(),
                    Expanded(
                      child: _activityMetric(
                        'TOTAL SALES',
                        'AED ${fmt.format(_stats?.totalSales ?? 0)}',
                        Icons.payments_rounded,
                        const Color(0xFF168A73),
                      ),
                    ),
                    _activityMetricDivider(),
                    Expanded(
                      child: _activityMetric(
                        'AVG. ORDER',
                        'AED ${fmt.format(_stats?.avgOrder ?? 0)}',
                        Icons.shopping_bag_rounded,
                        const Color(0xFF7655B7),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 15),
              Container(height: 1, color: _line),
              const SizedBox(height: 12),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'View full activity',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  SizedBox(width: 6),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: AppColors.primary,
                    size: 14,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _activityMetric(
      String label,
      String value,
      IconData icon,
      Color color,
      ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Column(
        children: [
          Icon(icon, size: 17, color: color),
          const SizedBox(height: 8),
          SizedBox(
            height: 22,
            width: double.infinity,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                maxLines: 1,
                style: const TextStyle(
                  color: _ink,
                  fontSize: 14,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: _muted,
              fontSize: 8,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _activityMetricDivider() {
    return Container(
      height: 43,
      width: 1,
      color: _line,
    );
  }

  Widget _buildBreakBanner(AuthService auth) {
    final start = auth.breakStartedLocal;
    final timeStr = start != null
        ? '${start.hour.toString().padLeft(2, '0')}:'
        '${start.minute.toString().padLeft(2, '0')}'
        : '';

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8EC),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFF2DDB8)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 390;

          final info = Row(
            children: [
              Container(
                width: 43,
                height: 43,
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEAC8),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.coffee_rounded,
                  color: Color(0xFFB87922),
                  size: 22,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'You are on break',
                      style: TextStyle(
                        color: Color(0xFF9B641A),
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Started at $timeStr',
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          final button = ElevatedButton.icon(
            onPressed: _endingBreak ? null : _endBreakAndOpenPos,
            icon: _endingBreak
                ? const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.white,
              ),
            )
                : const Icon(Icons.play_arrow_rounded, size: 17),
            label: const Text(
              'End Break',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFB87922),
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
          );

          if (compact) {
            return Column(
              children: [
                info,
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: button,
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 8),
              button,
            ],
          );
        },
      ),
    );
  }

  Widget _buildActiveShiftBanner(AuthService auth) {
    final opened = parseUtc(auth.shiftOpenedAt)?.toLocal();
    final timeStr = opened != null
        ? '${opened.hour.toString().padLeft(2, '0')}:'
        '${opened.minute.toString().padLeft(2, '0')}'
        : '';

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 15,
        vertical: 14,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFECF8F3),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFCBEBDD)),
      ),
      child: Row(
        children: [
          Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: const Color(0xFFD8F0E5),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.check_circle_rounded,
              color: Color(0xFF168A63),
              size: 22,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Shift is active',
                  style: TextStyle(
                    color: Color(0xFF167A59),
                    fontSize: 13,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Started at $timeStr',
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFD8F0E5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.circle,
                  size: 7,
                  color: Color(0xFF168A63),
                ),
                SizedBox(width: 5),
                Text(
                  'ACTIVE',
                  style: TextStyle(
                    color: Color(0xFF167A59),
                    fontSize: 8.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPosCard(bool hasShift, String? shiftOpenedAt) {
    final opened = parseUtc(shiftOpenedAt)?.toLocal();
    final timeStr = opened != null
        ? '${opened.hour.toString().padLeft(2, '0')}:'
        '${opened.minute.toString().padLeft(2, '0')}'
        : null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: _openPos,
        borderRadius: BorderRadius.circular(21),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                AppColors.primary,
                AppColors.primaryLight,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(21),
            boxShadow: [
              BoxShadow(
                color: AppColors.primary.withValues(alpha: 0.20),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 53,
                    height: 53,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.18),
                      ),
                    ),
                    child: const Icon(
                      Icons.point_of_sale_rounded,
                      color: Colors.white,
                      size: 27,
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'READY TO SERVE?',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 8.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          hasShift
                              ? 'Continue taking orders'
                              : 'Start taking orders',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.35,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          hasShift
                              ? (timeStr != null
                              ? 'Shift started at $timeStr'
                              : 'Your shift is ready to resume')
                              : 'Enter your PIN to open the POS',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.88),
                            fontSize: 10.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 17),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      hasShift
                          ? Icons.play_arrow_rounded
                          : Icons.lock_open_rounded,
                      color: AppColors.primary,
                      size: 20,
                    ),
                    const SizedBox(width: 9),
                    Text(
                      hasShift ? 'RESUME POS' : 'OPEN POS',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.arrow_forward_rounded,
                      color: AppColors.primary,
                      size: 17,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPrintLastShiftCard(int shiftId) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final button = ElevatedButton.icon(
            onPressed: () => _printLastShift(shiftId),
            icon: const Icon(Icons.print_rounded, size: 16),
            label: const Text(
              'Print',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              elevation: 0,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 15),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
            ),
          );

          final info = Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.09),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.receipt_long_rounded,
                  color: AppColors.primary,
                  size: 21,
                ),
              ),
              const SizedBox(width: 11),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Last shift summary',
                      style: TextStyle(
                        color: _ink,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Print your previous shift report',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );

          if (constraints.maxWidth < 350) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                info,
                const SizedBox(height: 11),
                Align(
                  alignment: Alignment.centerRight,
                  child: button,
                ),
              ],
            );
          }

          return Row(
            children: [
              Expanded(child: info),
              const SizedBox(width: 8),
              button,
            ],
          );
        },
      ),
    );
  }
}
