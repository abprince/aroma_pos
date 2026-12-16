import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/theme.dart';
import '../../models/branch_stats.dart';
import '../../models/staff_summary.dart';
import '../../services/auth_service.dart';
import '../../services/manager_service.dart';
import '../../widgets/user_avatar.dart';
import 'staff_detail_screen.dart';
import 'widgets/branch_summary_card.dart';
import 'widgets/staff_row_card.dart';

class ManagerDashboardScreen extends StatefulWidget {
  const ManagerDashboardScreen({super.key});

  @override
  State<ManagerDashboardScreen> createState() => _ManagerDashboardScreenState();
}

class _ManagerDashboardScreenState extends State<ManagerDashboardScreen> {
  final ManagerService _service = ManagerService();
  BranchStats? _branchStats;
  List<StaffSummary> _staff = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadAll());
  }

  Future<void> _loadAll() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _service.fetchBranchStats(),
        _service.fetchStaff(),
      ]);
      if (!mounted) return;
      setState(() {
        _branchStats = results[0] as BranchStats;
        _staff = results[1] as List<StaffSummary>;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openStaffDetail(StaffSummary staff) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StaffDetailScreen(userId: staff.userId),
      ),
    );
    _loadAll();
  }

  Future<void> _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Logout?'),
        content: const Text('You will need to sign in again.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Logout')),
        ],
      ),
    );
    if (confirm != true) return;
    if (!mounted) return;

    // Pop any pushed routes (POS, Tables, Orders, etc.) so only the root
    // router remains. Then logout() triggers _RootRouter to render LoginScreen.
    Navigator.of(context).popUntil((route) => route.isFirst);

    if (!mounted) return;
    await context.read<AuthService>().logout();
    // No pushReplacementNamed — _RootRouter handles routing on notifyListeners().
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final user = auth.user;

    return Scaffold(
      backgroundColor: AppColors.bgGray,
      appBar: AppBar(
        title: Row(
          children: [
            if (user != null)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: UserAvatar(
                  imageUrl: user.avatarUrl,
                  name: user.fullName,
                  size: 34,
                  backgroundColor: AppColors.primary,
                ),
              ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  user?.fullName ?? 'Manager',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w800),
                ),
                Text(
                  '${user?.role ?? ''} · ${user?.branchName ?? ''}',
                  style: const TextStyle(
                      fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loadAll,
            tooltip: 'Refresh',
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: _logout,
            tooltip: 'Logout',
          ),
        ],
      ),
      body: SafeArea(
        child: _loading && _branchStats == null
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? _buildError()
            : RefreshIndicator(
          onRefresh: _loadAll,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              BranchSummaryCard(
                stats: _branchStats,
                loading: false,
              ),
              const SizedBox(height: 20),
              _buildStaffSection(),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStaffSection() {
    final onShift = _staff.where((s) => s.status != 'off_shift').toList();
    final offShift = _staff.where((s) => s.status == 'off_shift').toList();
    onShift.sort((a, b) {
      if (a.status == b.status) return a.fullName.compareTo(b.fullName);
      return a.status == 'on_shift' ? -1 : 1;
    });
    offShift.sort((a, b) => a.fullName.compareTo(b.fullName));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                const Text('STAFF',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                        letterSpacing: 0.6)),
                const SizedBox(width: 8),
                Text('${_staff.length}',
                    style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w700)),
                const Spacer(),
                if (onShift.isNotEmpty)
                  Text('${onShift.length} on shift',
                      style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.success,
                          fontWeight: FontWeight.w700)),
              ],
            ),
          ),
          const Divider(height: 1),
          ...onShift.map((s) => StaffRowCard(
            staff: s,
            onTap: () => _openStaffDetail(s),
          )),
          if (onShift.isNotEmpty && offShift.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Divider(height: 1),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 4, 4, 4),
              child: Text('OFF SHIFT',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textMuted,
                      letterSpacing: 0.6)),
            ),
          ],
          ...offShift.map((s) => StaffRowCard(
            staff: s,
            onTap: () => _openStaffDetail(s),
          )),
        ],
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline,
                size: 48, color: AppColors.danger),
            const SizedBox(height: 12),
            Text('Failed to load: $_error',
                textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(onPressed: _loadAll, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}